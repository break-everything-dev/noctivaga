"""Animation clips as arrays, with the editing operations the characters need."""

from __future__ import annotations

from functools import lru_cache
from pathlib import Path

import numpy as np

from . import quat
from .glb import GlbReader
from .model import other_side
from .skeleton import Skeleton, two_bone

FPS = 30


class Clip:
    """Local rotations q (F,N,4) and translations t (F,N,3) sampled at 30 fps.

    A looping clip does not store its closing frame: frame F is frame 0 again.
    Every editing method returns a new clip.
    """

    def __init__(self, skel, q, t, loop=False):
        self.skel, self.q, self.t, self.loop = skel, quat.smooth_sign(q), np.array(t, float), loop

    # -- basics -----------------------------------------------------------
    def __len__(self):
        return len(self.q)

    @property
    def seconds(self):
        return (len(self) if self.loop else len(self) - 1) / FPS

    def copy(self):
        return Clip(self.skel, self.q.copy(), self.t.copy(), self.loop)

    def fk(self):
        return self.skel.fk(self.q, self.t)

    def i(self, bone):
        return self.skel.index[bone]

    # -- time -------------------------------------------------------------
    def sample(self, frames):
        """Values at fractional frames, wrapping when looped."""
        n = len(self)
        frames = np.asarray(frames, float)
        if self.loop:
            lo = np.floor(frames).astype(int) % n
            hi = (lo + 1) % n
        else:
            frames = np.clip(frames, 0, n - 1)
            lo = np.minimum(np.floor(frames).astype(int), n - 1)
            hi = np.minimum(lo + 1, n - 1)
        w = frames - np.floor(frames)
        q = quat.slerp(self.q[lo], self.q[hi], w[:, None])
        t = self.t[lo] * (1 - w[:, None, None]) + self.t[hi] * w[:, None, None]
        return q, t

    def retime(self, seconds=None, warp=None, loop=None):
        """Resample to a length; warp maps 0..1 output time to 0..1 source time."""
        loop = self.loop if loop is None else loop
        seconds = seconds or self.seconds
        n = max(2, int(round(seconds * FPS)) + (0 if loop else 1))
        u = np.arange(n) / (n if loop else n - 1)
        if warp is not None:
            u = warp(u)
        span = len(self) if self.loop else len(self) - 1
        q, t = self.sample(u * span)
        return Clip(self.skel, q, t, loop)

    def cut(self, start, end):
        """Seconds."""
        n = max(2, int(round((end - start) * FPS)) + 1)
        q, t = self.sample(np.linspace(start, end, n) * FPS)
        return Clip(self.skel, q, t, False)

    def shift(self, fraction):
        """Rotate the phase of a loop."""
        q, t = self.sample(np.arange(len(self)) + fraction * len(self))
        return Clip(self.skel, q, t, True)

    def reverse(self):
        return Clip(self.skel, self.q[::-1], self.t[::-1], self.loop)

    def hold(self, frame, seconds, loop=True):
        n = max(2, int(round(seconds * FPS)) + (0 if loop else 1))
        q, t = self.sample(np.full(n, float(frame)))
        return Clip(self.skel, q, t, loop)

    def make_loop(self, blend=0.25):
        """Close a non-looping clip by cross-fading its tail into its head."""
        k = max(2, int(round(blend * FPS)))
        n = len(self) - k
        q, t = self.q[:n].copy(), self.t[:n].copy()
        w = np.linspace(0, 1, k + 1)[1:]
        w = w * w * (3 - 2 * w)
        # The last k source frames fade out over the first k of the loop.
        q[:k] = quat.slerp(self.q[n:n + k], q[:k], w[:, None])
        t[:k] = self.t[n:n + k] * (1 - w[:, None, None]) + t[:k] * w[:, None, None]
        return Clip(self.skel, q, t, True)

    def then(self, other, blend=0.2):
        """Play another clip after this one with an eased overlap."""
        k = max(1, int(round(blend * FPS)))
        a_q, a_t = self.sample(np.arange(len(self) - k, len(self)))
        w = (np.arange(k) + 0.5) / k
        w = w * w * (3 - 2 * w)
        b = other.cut(0, other.seconds) if other.loop else other
        q = np.concatenate([self.q[:-k], quat.slerp(a_q, b.q[:k], w[:, None]), b.q[k:]])
        t = np.concatenate([self.t[:-k], a_t * (1 - w[:, None, None]) + b.t[:k] * w[:, None, None], b.t[k:]])
        return Clip(self.skel, q, t, False)

    # -- pose -------------------------------------------------------------
    def match(self, other):
        """The other clip resampled to this clip's frames."""
        if len(other) == len(self) and other.loop == self.loop:
            return other
        if len(other) == 1:
            return Clip(self.skel, np.repeat(other.q, len(self), 0), np.repeat(other.t, len(self), 0), self.loop)
        return other.retime(self.seconds, loop=self.loop)

    def blend(self, other, weight, bones=None):
        """weight: scalar or per-frame array; bones: names or (name, weight) dict."""
        other = self.match(other)
        w = np.broadcast_to(np.asarray(weight, float), (len(self),))
        mask = np.ones(len(self.skel.names)) if bones is None else np.zeros(len(self.skel.names))
        if bones is not None:
            pairs = bones.items() if isinstance(bones, dict) else ((b, 1.0) for b in bones)
            for name, value in pairs:
                mask[self.skel.index[name]] = value
        full = w[:, None] * mask[None]
        q = quat.slerp(self.q, other.q, full)
        t = self.t * (1 - full[..., None]) + other.t * full[..., None]
        return Clip(self.skel, q, t, self.loop)

    def layer(self, other, root_bone, weight=1.0, feather=None):
        """Replace a branch of the skeleton with another clip's."""
        bones = {self.skel.names[i]: 1.0 for i in self.skel.descendants(root_bone)}
        bones.update(feather or {})
        return self.blend(other, weight, bones)

    def turn(self, bone, x=0.0, y=0.0, z=0.0, space="world"):
        """Add a rotation in degrees (scalars or per-frame) about model axes.

        world: about the model's X (right to left), Y (up), Z (forward) through
        the joint. local: about the bone's own axes.
        """
        n, out, i = len(self), self.copy(), self.i(bone)
        extra = quat.euler(*(np.broadcast_to(np.asarray(v, float), (n,)) for v in (x, y, z)))
        if space == "local":
            out.q[:, i] = quat.mul(out.q[:, i], extra)
        else:
            rot, _ = out.fk()
            p = self.skel.parents[i]
            parent = rot[:, p] if p >= 0 else np.broadcast_to((0, 0, 0, 1.0), (n, 4))
            out.q[:, i] = quat.mul(quat.inv(parent), quat.mul(extra, rot[:, i]))
        return out

    def set_global(self, bone, rotation):
        out, i = self.copy(), self.i(bone)
        rot, _ = out.fk()
        out.q[:, i] = quat.mul(quat.inv(rot[:, self.skel.parents[i]]), rotation)
        return out

    def move(self, x=0.0, y=0.0, z=0.0, bone="pelvis"):
        """Shift a bone in model space (metres, scalars or per-frame)."""
        out, i = self.copy(), self.i(bone)
        rot, _ = out.fk()
        delta = np.stack([np.broadcast_to(np.asarray(v, float), (len(self),)) for v in (x, y, z)], -1)
        out.t[:, i] += quat.rotate(quat.inv(rot[:, self.skel.parents[i]]), delta)
        return out

    def reach(self, chain, target, pole=None, weight=1.0, hand=None):
        """Two-bone IK. chain: (upper, lower, end) names, target (F,3) global.

        hand: optional global rotation for the end bone; by default it keeps the
        orientation it had.
        """
        n = len(self)
        a, b, c = (self.i(x) for x in chain)
        rot, pos = self.fk()
        w = np.broadcast_to(np.asarray(weight, float), (n,))[:, None]
        goal = pos[:, c] * (1 - w) + np.broadcast_to(target, (n, 3)) * w
        if pole is None:
            line = pos[:, c] - pos[:, a]
            along = quat.normalize(line)
            pole = pos[:, b] - pos[:, a]
            pole = pole - np.sum(pole * along, -1, keepdims=True) * along
        pole = np.broadcast_to(np.asarray(pole, float), (n, 3))
        mid, end = two_bone(pos[:, a], pos[:, b], pos[:, c], goal, pole)
        upper = quat.mul(quat.between(pos[:, b] - pos[:, a], mid - pos[:, a]), rot[:, a])
        lower_was = quat.rotate(quat.mul(upper, quat.inv(rot[:, a])), pos[:, c] - pos[:, b])
        lower = quat.mul(quat.between(lower_was, end - mid),
                         quat.mul(quat.mul(upper, quat.inv(rot[:, a])), rot[:, b]))
        tip = rot[:, c] if hand is None else quat.slerp(rot[:, c], np.broadcast_to(hand, (n, 4)), w[:, 0])
        out = self.copy()
        pa = self.skel.parents[a]
        out.q[:, a] = quat.mul(quat.inv(rot[:, pa]), upper)
        out.q[:, b] = quat.mul(quat.inv(upper), lower)
        out.q[:, c] = quat.mul(quat.inv(lower), tip)
        return out

    def in_place(self, axes="xz", bone="pelvis", average=True):
        """Remove travel: keep only the wobble around a straight line."""
        out, i = self.copy(), self.i(bone)
        rot, pos = out.fk()
        p = pos[:, i].copy()
        n = len(self)
        for axis, name in enumerate("xyz"):
            if name not in axes:
                continue
            if self.loop:
                continue
            drift = np.linspace(p[0, axis], p[-1, axis], n)
            p[:, axis] -= drift - (p[0, axis] if not average else 0)
        parent = self.skel.parents[i]
        out.t[:, i] = quat.rotate(quat.inv(rot[:, parent]), p - pos[:, parent])
        return out

    def smooth(self, sigma, bones=None):
        """Gaussian smoothing in frames."""
        from scipy.ndimage import gaussian_filter1d

        mode = "wrap" if self.loop else "nearest"
        out = self.copy()
        pick = slice(None) if bones is None else [self.i(b) for b in bones]
        out.q[:, pick] = quat.normalize(gaussian_filter1d(self.q[:, pick], sigma, axis=0, mode=mode))
        out.t[:, pick] = gaussian_filter1d(self.t[:, pick], sigma, axis=0, mode=mode)
        return out

    def mirror(self):
        """Swap left and right (names ending in _l/_r), reflecting X."""
        rot, pos = self.fk()
        rest_rot, _ = self.skel.rest_global()
        swap = [self.skel.index.get(other_side(n), i) for i, n in enumerate(self.skel.names)]
        delta = quat.mul(rot, quat.inv(rest_rot)[None])
        delta = delta[:, swap] * np.array([1, -1, -1, 1.0])
        new = quat.mul(delta, rest_rot[None])
        out = self.copy()
        for i, p in enumerate(self.skel.parents):
            out.q[:, i] = new[:, i] if p < 0 else quat.mul(quat.inv(new[:, p]), new[:, i])
        # Translations of bones that move (pelvis and props) reflect about X.
        for i, p in enumerate(self.skel.parents):
            j = swap[i]
            offset = quat.rotate(rot[:, self.skel.parents[j]], self.t[:, j]) if p >= 0 else self.t[:, j]
            moved = np.abs(self.t[:, j] - self.skel.rest_t[j]).max() > 1e-6
            if moved:
                offset = offset * np.array([-1, 1, 1.0])
                out.t[:, i] = quat.rotate(quat.inv(new[:, p]), offset) if p >= 0 else offset
            else:
                out.t[:, i] = self.skel.rest_t[i]
        return Clip(self.skel, out.q, out.t, self.loop)


class ClipLibrary:
    """Loads Mesh2Motion clips onto a (possibly re-proportioned) skeleton."""

    def __init__(self, folder, skel, source_skel, rename=None, hips="pelvis"):
        self.folder, self.skel, self.source, self.hips = Path(folder), skel, source_skel, hips
        self.rename = rename or {}
        a, b = source_skel.index[hips], skel.index[hips]
        self.scale = np.linalg.norm(skel.rest_t[b]) / np.linalg.norm(source_skel.rest_t[a])

    @lru_cache(maxsize=None)
    def __call__(self, name, loop=False):
        data = GlbReader(self.folder / f"{name}.glb")
        anim, nodes = data.json["animations"][0], data.json["nodes"]
        tracks, last = [], 0.0
        for channel in anim["channels"]:
            node = nodes[channel["target"]["node"]]["name"]
            path = channel["target"]["path"]
            sampler = anim["samplers"][channel["sampler"]]
            times = data.accessor(sampler["input"]).ravel()
            tracks.append((self.rename.get(node, node), path, times, data.accessor(sampler["output"])))
            last = max(last, times[-1])
        n = max(2, int(round(last * FPS)) + 1)
        when = np.linspace(0, last, n)
        q = np.repeat(self.skel.rest_q[None], n, 0)
        t = np.repeat(self.skel.rest_t[None], n, 0)
        for bone, path, times, values in tracks:
            i = self.skel.index.get(bone)
            if i is None or path == "scale":
                continue
            lo = np.clip(np.searchsorted(times, when, "right") - 1, 0, max(len(times) - 2, 0))
            hi = np.minimum(lo + 1, len(times) - 1)
            w = np.clip((when - times[lo]) / np.maximum(times[hi] - times[lo], 1e-6), 0, 1)
            if path == "rotation":
                q[:, i] = quat.slerp(values[lo], values[hi], w)
            elif bone in (self.hips, "root"):
                t[:, i] = (values[lo] * (1 - w[:, None]) + values[hi] * w[:, None]) * self.scale
        clip = Clip(self.skel, q, t, False)
        if loop:
            clip = Clip(self.skel, clip.q[:-1], clip.t[:-1], True)
        return clip
