"""Baked secondary motion for chains of cloak_*, robe_* and hair_* bones: a small Verlet cloth."""

from __future__ import annotations

import numpy as np

from . import quat
from .clips import FPS, Clip


class Chains:
    """Bone chains that hang, swing, keep their spacing and stay outside the body.

    names: list of chains, each a list of bone names from the top down; tips: the
    end of each chain. capsules: (point, point, radius), where a point is a bone
    name or (bone, offset in rest-pose model axes). ring: the last chain hangs
    beside the first. outward: legs push the cloth straight away from the body,
    so that it never parts round them (always so for a ring).
    """

    def __init__(self, skel, names, tips, capsules, stiff=0.10, drag=0.10, gravity=9.0, spacing=0.35, ring=False, outward=False):
        self.skel, self.names = skel, names
        self.stiff, self.drag, self.gravity, self.spacing, self.ring = stiff, drag, gravity, spacing, ring
        self.rot, self.pos = skel.rest_global()
        self.ids = np.array([[skel.index[b] for b in chain] for chain in names])
        self.anchor = skel.parents[self.ids[0, 0]]
        self.rest = np.concatenate([self.pos[self.ids], np.asarray(tips, float)[:, None]], 1)
        self.length = np.linalg.norm(np.diff(self.rest, axis=1), axis=2)
        ends = [c[0] for c in capsules] + [c[1] for c in capsules]
        ends = [(e, (0, 0, 0)) if isinstance(e, str) else e for e in ends]
        self._ends = (np.array([skel.index[e[0]] for e in ends]), np.array([e[1] for e in ends], float),
                      np.array([c[2] for c in capsules], float))
        # A closed skirt is pushed straight out from the body, so that it never parts round a leg.
        away = (self.rest[:, 1] - self.pos[self.anchor]) * (1, 0, 1)
        self.away = quat.normalize(away) if ring or outward else None
        a, b = self._pairs(self.rest)
        self.gap = np.linalg.norm(b - a, axis=2)

    def _pairs(self, p):
        return (p, np.roll(p, -1, 0)) if self.ring else (p[:-1], p[1:])

    def bake(self, clip, travel=(0, 0, 0), flutter=0.35, settle=1.0, passes=3, substeps=3, floor=0.02):
        """Return the clip with the chain bones animated.

        travel: how fast the body really moves (m/s, model space) in an in-place
        clip; the air it meets lifts the cloth. flutter: strength of the gusts.
        floor: height the joints stay above; None for someone who is held in the air.
        """
        rot, pos = clip.fk()
        n, a = len(clip), self.anchor
        floor = -99.0 if floor is None else floor
        lead = quat.mul(rot[:, a], quat.inv(self.rot[a])[None])
        # Where the chains would be if they were rigidly fixed to the body.
        target = pos[:, a][:, None, None] + quat.rotate(lead[:, None, None], (self.rest - self.pos[a])[None])
        if clip.loop:
            order = np.tile(np.arange(n), passes)
        else:
            order = np.concatenate([np.zeros(int(settle * FPS), int), np.arange(n)])
        record = len(order) - n
        p, old = target[0].copy(), target[0].copy()
        out = np.empty((n,) + p.shape)
        dt = 1 / FPS / substeps
        air = -np.asarray(travel, float)
        speed = np.linalg.norm(air)
        chain, depth = np.arange(len(p))[:, None], np.linspace(0, 1, p.shape[1])[None]
        previous = target[order[0]]
        for step, f in enumerate(order):
            if clip.loop:
                phase, second = 4 * np.pi * f / n, 6 * np.pi * f / n
            else:
                phase, second = step / FPS * 5.0, step / FPS * 8.5
            gust = flutter * (np.sin(phase + chain * 1.3 - depth * 2.6) + .5 * np.sin(second + chain * 2.1 - depth * 4 + 1))
            blow = air[None, None] * (1 + gust[..., None]) + np.array([1.0, 0, 0]) * (gust * speed * .35)[..., None]
            body = self._body(rot[f], pos[f])
            out_way = None if self.away is None else quat.rotate(lead[f][None], self.away)
            self._out = out_way
            for sub in range(substeps):
                goal = previous + (target[f] - previous) * ((sub + 1) / substeps)
                force = np.array([0, -self.gravity, 0]) + (blow - (p - old) / dt) * self.drag * 12
                old, p = p, p + (p - old) * .985 + force * dt * dt
                p[:, 0] = goal[:, 0]
                self._shape(p, goal)
                for _ in range(2):
                    self._spread(p)
                    self._collide(p, body, out_way)
                    p[:, 0] = goal[:, 0]
                    self._lengths(p)
                self._lengths(p, floor)
            previous = target[f]
            if step >= record:
                out[step - record] = p
        return self._to_bones(clip, self._close(out) if clip.loop else out, rot)

    def _shape(self, p, goal):
        """Pull each segment gently towards the direction it was made with."""
        for k in range(1, p.shape[1]):
            want = p[:, k - 1] + quat.normalize(goal[:, k] - goal[:, k - 1]) * self.length[:, k - 1, None]
            p[:, k] += (want - p[:, k]) * self.stiff * (1.4 if k == 1 else 1.0)

    def _lengths(self, p, floor=None):
        """Restore every segment's length; with a floor, a joint that would sink slides out along it instead."""
        for k in range(1, p.shape[1]):
            d, size = p[:, k] - p[:, k - 1], self.length[:, k - 1]
            d = d * (size / np.sqrt(np.einsum("ij,ij->i", d, d) + 1e-12))[:, None]
            if floor is not None:
                drop = np.maximum(floor - p[:, k - 1, 1], -size)
                sunk = d[:, 1] < drop
                flat = d * (1, 0, 1) if self.away is None else d * (1, 0, 1) + self._out * .02
                flat = quat.normalize(flat + 1e-6) * np.sqrt(np.maximum(size**2 - drop**2, 0))[:, None]
                flat[:, 1] = drop
                d = np.where(sunk[:, None], flat, d)
            p[:, k] = p[:, k - 1] + d

    def _spread(self, p):
        """Neighbouring chains keep between 0.7 and 1.15 of their spacing."""
        a, b = self._pairs(p)
        d = b - a
        size = np.maximum(np.linalg.norm(d, axis=2), 1e-6)
        fix = (size - np.clip(size, self.gap * .70, self.gap * 1.15)) / size * self.spacing
        move = d * fix[..., None]
        move[:, 0] = 0
        if self.ring:
            p += move - np.roll(move, 1, 0)
        else:
            p[:-1] += move
            p[1:] -= move

    def _body(self, rot, pos):
        """Capsule axes and radii for one frame, ready for _collide."""
        i, offset, radius = self._ends
        turn = quat.mul(rot[i], quat.inv(self.rot[i]))
        points = pos[i] + quat.rotate(turn, offset)
        a, b = points[:len(radius)], points[len(radius):]
        ab = b - a
        return a, ab, np.maximum(np.einsum("ij,ij->i", ab, ab), 1e-9), radius

    @staticmethod
    def _collide(p, body, away=None):
        """Push joints out of the capsule they are deepest in."""
        a, ab, size2, radius = body
        q = p[:, 1:].reshape(-1, 3)
        rel = q[:, None] - a
        h = np.clip(np.einsum("ijk,jk->ij", rel, ab) / size2, 0, 1)
        d = rel - h[..., None] * ab
        far = np.sqrt(np.einsum("ijk,ijk->ij", d, d))
        depth = radius - far
        k = depth.argmax(1)
        row = np.arange(len(q))
        if away is None:
            push = np.maximum(depth[row, k], 0) / np.maximum(far[row, k], 1e-6)
            q = q + d[row, k] * push[:, None]
        else:
            o = np.repeat(away, p.shape[1] - 1, 0)
            along = np.einsum("ijk,ik->ij", d, o)
            root = np.sqrt(np.maximum(along**2 - (far**2 - radius**2), 0))
            q = q + o * np.where(depth > 0, root - along, 0).max(1)[:, None]
        p[:, 1:] = q.reshape(p[:, 1:].shape)

    @staticmethod
    def _close(out, share=0.35):
        """Spread the small gap between the end and the start of a loop over its last third."""
        k = max(2, int(len(out) * share))
        gap = out[0] - (2 * out[-1] - out[-2])
        w = np.linspace(0, 1, k)[:, None, None, None]
        out[len(out) - k:] += gap[None] * (w * w * (3 - 2 * w))
        return out

    def _to_bones(self, clip, points, rot):
        out, a, count = clip.copy(), self.anchor, len(self.names)
        parent = np.repeat(rot[:, None, a], count, 1)
        parent_rest = np.repeat(self.rot[None, None, a], count, 1)
        for k in range(self.ids.shape[1]):
            rest = quat.normalize(self.rest[:, k + 1] - self.rest[:, k])[None]
            now = quat.normalize(points[:, :, k + 1] - points[:, :, k])
            carried = quat.mul(parent, quat.inv(parent_rest))
            turn = quat.mul(quat.between(quat.rotate(carried, np.broadcast_to(rest, now.shape)), now), carried)
            here_rest = self.rot[self.ids[:, k]][None]
            here = quat.mul(turn, here_rest)
            out.q[:, self.ids[:, k]] = quat.mul(quat.inv(parent), here)
            parent, parent_rest = here, here_rest
        return Clip(clip.skel, out.q, out.t, clip.loop)
