"""Minimal glTF binary reader and writer.

Reads the meshopt-compressed Mesh2Motion clips (which Blender's importer cannot
open without an optional native library) and writes the game's models with
external textures, exact clip names and quantisation-free skinning data.
"""

from __future__ import annotations

import json
import struct
from pathlib import Path

import numpy as np

_COMPONENT = {
    5120: np.int8, 5121: np.uint8, 5122: np.int16,
    5123: np.uint16, 5125: np.uint32, 5126: np.float32,
}
_WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class GlbReader:
    """Random access to the accessors, nodes and clips of one .glb file."""

    def __init__(self, path):
        raw = Path(path).read_bytes()
        length = struct.unpack("<I", raw[12:16])[0]
        self.json = json.loads(raw[20:20 + length])
        self._bin = raw[20 + length + 8:]
        self._views = {}

    def _view(self, index):
        if index in self._views:
            return self._views[index]
        view = self.json["bufferViews"][index]
        packed = view.get("extensions", {}).get("EXT_meshopt_compression")
        if packed is None:
            start = view.get("byteOffset", 0)
            data = np.frombuffer(self._bin[start:start + view["byteLength"]], np.uint8)
            stride = view.get("byteStride")
        else:
            data, stride = self._unpack(packed), packed["byteStride"]
        self._views[index] = (data, stride)
        return self._views[index]

    def _unpack(self, ext):
        import meshoptimizer as mo

        start = ext.get("byteOffset", 0)
        source = self._bin[start:start + ext["byteLength"]]
        count, stride = ext["count"], ext["byteStride"]
        if ext["mode"] == "ATTRIBUTES":
            out = mo.decode_vertex_buffer(count, stride, source)
        else:
            out = mo.decode_index_buffer(count, stride, source)
        out = np.ascontiguousarray(out)
        kind = ext.get("filter", "NONE")
        if kind != "NONE":
            decode = {
                "QUATERNION": mo.decode_filter_quat,
                "EXPONENTIAL": mo.decode_filter_exp,
                "OCTAHEDRAL": mo.decode_filter_oct,
            }[kind]
            result = decode(out, count, stride)
            out = out if result is None else result
        return np.frombuffer(np.ascontiguousarray(out).tobytes(), np.uint8)

    def accessor(self, index):
        info = self.json["accessors"][index]
        dtype, width = np.dtype(_COMPONENT[info["componentType"]]), _WIDTH[info["type"]]
        data, stride = self._view(info["bufferView"])
        offset, item = info.get("byteOffset", 0), dtype.itemsize * width
        stride = stride or item
        rows = np.lib.stride_tricks.as_strided(
            data[offset:], (info["count"], item), (stride, 1)
        )
        out = np.frombuffer(rows.tobytes(), dtype).reshape(info["count"], width)
        if info.get("normalized"):
            out = np.clip(out.astype(np.float32) / np.iinfo(dtype).max, -1, 1)
        return out

    def meshes(self):
        """Yield (node name, primitive dict of arrays) for every mesh primitive."""
        for node in self.json["nodes"]:
            if "mesh" not in node:
                continue
            for prim in self.json["meshes"][node["mesh"]]["primitives"]:
                item = {k: self.accessor(v) for k, v in prim["attributes"].items()}
                item["indices"] = self.accessor(prim["indices"]).reshape(-1, 3)
                item["skin"] = node.get("skin")
                yield node.get("name"), item


class GlbWriter:
    """Collects nodes, meshes, skins and clips, then writes one .glb."""

    def __init__(self, generator="noctivaga art pipeline"):
        self.json = {
            "asset": {"version": "2.0", "generator": generator},
            "scene": 0, "scenes": [{"nodes": []}], "nodes": [],
            "bufferViews": [], "accessors": [],
        }
        self._chunks, self._size = [], 0

    def add(self, key, item):
        self.json.setdefault(key, []).append(item)
        return len(self.json[key]) - 1

    def array(self, data, target=None, bounds=False, normalized=False):
        data = np.ascontiguousarray(data)
        component = next(k for k, v in _COMPONENT.items() if np.dtype(v) == data.dtype)
        width = 1 if data.ndim == 1 else data.shape[1]
        kind = {v: k for k, v in _WIDTH.items()}[width]
        raw = data.tobytes()
        raw += b"\0" * (-len(raw) % 4)
        view = {"buffer": 0, "byteOffset": self._size, "byteLength": len(raw)}
        if target:
            view["target"] = target
        self._chunks.append(raw)
        self._size += len(raw)
        info = {"bufferView": self.add("bufferViews", view), "componentType": component,
                "count": len(data), "type": kind}
        if normalized:
            info["normalized"] = True
        if bounds:
            flat = data.reshape(len(data), -1)
            info["min"], info["max"] = flat.min(0).tolist(), flat.max(0).tolist()
        return self.add("accessors", info)

    def node(self, name, parent=None, **fields):
        index = self.add("nodes", {"name": name, **fields})
        if parent is None:
            self.json["scenes"][0]["nodes"].append(index)
        else:
            self.json["nodes"][parent].setdefault("children", []).append(index)
        return index

    def texture(self, uri):
        """Reference an external image (webp, png or jpg) by relative path."""
        for i, image in enumerate(self.json.get("images", [])):
            if image["uri"] == uri:
                return i
        kinds = {".webp": "image/webp", ".png": "image/png", ".jpg": "image/jpeg"}
        image = self.add("images", {"uri": uri, "mimeType": kinds[Path(uri).suffix]})
        if not self.json.get("samplers"):
            self.add("samplers", {"magFilter": 9729, "minFilter": 9987})
        if uri.endswith(".webp"):
            self._extension("EXT_texture_webp")
            entry = {"sampler": 0, "extensions": {"EXT_texture_webp": {"source": image}}}
        else:
            entry = {"sampler": 0, "source": image}
        return self.add("textures", entry)

    def _extension(self, name):
        used = self.json.setdefault("extensionsUsed", [])
        if name not in used:
            used.append(name)

    def material(self, name, textures=None, *, color=(1, 1, 1, 1), metallic=1.0,
                 roughness=1.0, emissive=(0, 0, 0), strength=1.0, double_sided=False):
        """textures: dict with any of albedo, normal, orm, emission -> relative uri."""
        textures = textures or {}
        pbr = {"baseColorFactor": list(color), "metallicFactor": metallic,
               "roughnessFactor": roughness}
        item = {"name": name, "pbrMetallicRoughness": pbr}
        if "albedo" in textures:
            pbr["baseColorTexture"] = {"index": self.texture(textures["albedo"])}
        if "orm" in textures:
            slot = {"index": self.texture(textures["orm"])}
            pbr["metallicRoughnessTexture"] = slot
            item["occlusionTexture"] = dict(slot)
        if "normal" in textures:
            item["normalTexture"] = {"index": self.texture(textures["normal"])}
        if "emission" in textures:
            item["emissiveTexture"] = {"index": self.texture(textures["emission"])}
        if any(emissive):
            item["emissiveFactor"] = list(emissive)
            if strength != 1.0:
                self._extension("KHR_materials_emissive_strength")
                item["extensions"] = {
                    "KHR_materials_emissive_strength": {"emissiveStrength": strength}}
        if double_sided:
            item["doubleSided"] = True
        return self.add("materials", item)

    def save(self, path):
        body = b"".join(self._chunks)
        self.json["buffers"] = [{"byteLength": len(body)}]
        head = json.dumps(self.json, separators=(",", ":")).encode()
        head += b" " * (-len(head) % 4)
        total = 12 + 8 + len(head) + 8 + len(body)
        Path(path).parent.mkdir(parents=True, exist_ok=True)
        with open(path, "wb") as out:
            out.write(struct.pack("<III", 0x46546C67, 2, total))
            out.write(struct.pack("<II", len(head), 0x4E4F534A) + head)
            out.write(struct.pack("<II", len(body), 0x004E4942) + body)
