"""Skeletons, poses and forward/inverse kinematics on numpy arrays."""

from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np

from . import quat
from .glb import GlbReader


@dataclass
class Skeleton:
    """Bones in parent-before-child order. Rest is local (translation, rotation)."""

    names: list
    parents: list
    rest_t: np.ndarray
    rest_q: np.ndarray
    index: dict = field(init=False)

    def __post_init__(self):
        self.index = {n: i for i, n in enumerate(self.names)}

    @classmethod
    def from_glb(cls, path, rename=None):
        data = GlbReader(path).json
        nodes = data["nodes"]
        joints = set(data["skins"][0]["joints"])
        parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
        order = []

        def visit(i):
            if i in joints:
                order.append(i)
            for child in nodes[i].get("children", []):
                visit(child)

        for i in range(len(nodes)):
            if i not in parent:
                visit(i)
        slot = {n: k for k, n in enumerate(order)}
        rename = rename or {}
        return cls(
            [rename.get(nodes[i]["name"], nodes[i]["name"]) for i in order],
            [slot.get(parent.get(i), -1) for i in order],
            np.array([nodes[i].get("translation", (0, 0, 0)) for i in order], float),
            np.array([nodes[i].get("rotation", (0, 0, 0, 1)) for i in order], float),
        )

    def copy(self):
        return Skeleton(list(self.names), list(self.parents), self.rest_t.copy(), self.rest_q.copy())

    def add(self, name, parent, position, forward=None, up=(0, 0, 1)):
        """Append a bone at a global rest position, its Y axis along `forward`."""
        rot, pos = self.rest_global()
        p = self.index[parent]
        q = rot[p] if forward is None else quat.look(np.asarray(forward, float), up)
        self.names.append(name)
        self.parents.append(p)
        self.rest_t = np.vstack([self.rest_t, quat.rotate(quat.inv(rot[p]), np.asarray(position, float) - pos[p])])
        self.rest_q = np.vstack([self.rest_q, quat.mul(quat.inv(rot[p]), q)])
        self.index[name] = len(self.names) - 1
        return self.index[name]

    def rest_global(self):
        rot, pos = self.fk(self.rest_q[None], self.rest_t[None])
        return rot[0], pos[0]

    def fk(self, q, t):
        """Local rotations (F,N,4) and translations (F,N,3) to global."""
        rot, pos = np.empty_like(q), np.empty_like(t)
        for i, p in enumerate(self.parents):
            if p < 0:
                rot[:, i], pos[:, i] = q[:, i], t[:, i]
            else:
                rot[:, i] = quat.mul(rot[:, p], q[:, i])
                pos[:, i] = pos[:, p] + quat.rotate(rot[:, p], t[:, i])
        return rot, pos

    def descendants(self, name):
        found = {self.index[name]}
        for i, p in enumerate(self.parents):
            if p in found:
                found.add(i)
        return sorted(found)

    def matrices(self, rot, pos):
        out = np.zeros(rot.shape[:-1] + (4, 4))
        out[..., :3, :3] = quat.to_matrix(rot)
        out[..., :3, 3] = pos
        out[..., 3, 3] = 1
        return out


def two_bone(root, mid, end, target, pole, stretch=0.999):
    """Analytic two-bone IK on global positions.

    Returns the new mid and end positions. `pole` is a direction the joint
    should bend towards.
    """
    a = np.linalg.norm(mid - root, axis=-1, keepdims=True)
    b = np.linalg.norm(end - mid, axis=-1, keepdims=True)
    line = target - root
    dist = np.linalg.norm(line, axis=-1, keepdims=True)
    reach = np.clip(dist, np.abs(a - b) + 1e-4, (a + b) * stretch)
    along = line / np.maximum(dist, 1e-9)
    x = (a * a - b * b + reach * reach) / (2 * reach)
    h = np.sqrt(np.maximum(a * a - x * x, 0))
    side = pole - np.sum(pole * along, -1, keepdims=True) * along
    side = quat.normalize(side)
    return root + along * x + side * h, root + along * reach
