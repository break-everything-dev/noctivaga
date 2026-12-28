"""Vectorised quaternion (x, y, z, w) and small-matrix maths."""

from __future__ import annotations

import numpy as np


def normalize(v, axis=-1):
    return v / np.maximum(np.sqrt(np.sum(v * v, axis=axis, keepdims=True)), 1e-9)


def cross(a, b):
    """np.cross for (..., 3) arrays, several times faster on small ones."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    return np.stack([a[..., 1] * b[..., 2] - a[..., 2] * b[..., 1],
                     a[..., 2] * b[..., 0] - a[..., 0] * b[..., 2],
                     a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]], -1)


def mul(a, b):
    ax, ay, az, aw = np.moveaxis(np.asarray(a, float), -1, 0)
    bx, by, bz, bw = np.moveaxis(np.asarray(b, float), -1, 0)
    return np.stack([
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz], -1)


def inv(q):
    return np.asarray(q) * np.array([-1.0, -1.0, -1.0, 1.0])


def rotate(q, v):
    q, v = np.asarray(q, float), np.asarray(v, float)
    u, w = q[..., :3], q[..., 3:4]
    t = 2 * cross(u, v)
    return v + w * t + cross(u, t)


def axis_angle(axis, degrees):
    axis = normalize(np.asarray(axis, float))
    half = np.radians(np.asarray(degrees, float))[..., None] / 2
    return np.concatenate([np.broadcast_to(axis, half.shape[:-1] + (3,)) * np.sin(half),
                           np.cos(half)], -1)


def euler(x=0.0, y=0.0, z=0.0):
    """Degrees, applied X then Y then Z about fixed axes."""
    return mul(axis_angle((0, 0, 1), z), mul(axis_angle((0, 1, 0), y), axis_angle((1, 0, 0), x)))


def between(a, b):
    """Shortest rotation taking direction a to direction b."""
    a, b = normalize(np.asarray(a, float)), normalize(np.asarray(b, float))
    a, b = np.broadcast_arrays(a, b)
    w = 1 + np.sum(a * b, -1, keepdims=True)
    q = np.concatenate([cross(a, b), w], -1)
    flipped = w[..., 0] < 1e-6
    if np.any(flipped):
        side = np.cross(a, (1.0, 0.0, 0.0))
        alt = np.cross(a, (0.0, 1.0, 0.0))
        pick = np.linalg.norm(side, axis=-1, keepdims=True) > 1e-3
        turn = np.concatenate([normalize(np.where(pick, side, alt)), 0 * w], -1)
        q = np.where(flipped[..., None], turn, q)
    return normalize(q)


def slerp(a, b, t):
    a, b = np.broadcast_arrays(np.asarray(a, float), np.asarray(b, float))
    t = np.asarray(t, float)
    t = t[..., None] if t.ndim else t
    dot = np.sum(a * b, -1, keepdims=True)
    b = np.where(dot < 0, -b, b)
    dot = np.clip(np.abs(dot), 0, 1)
    theta = np.arccos(dot)
    s = np.sin(theta)
    near = s < 1e-5
    safe = np.where(near, 1, s)
    wa = np.where(near, 1 - t, np.sin((1 - t) * theta) / safe)
    wb = np.where(near, t, np.sin(t * theta) / safe)
    return normalize(wa * a + wb * b)


def from_matrix(m):
    m = np.asarray(m, float)
    shape = m.shape[:-2]
    m = m.reshape(-1, 3, 3)
    t = np.stack([
        1 + m[:, 0, 0] - m[:, 1, 1] - m[:, 2, 2], 1 - m[:, 0, 0] + m[:, 1, 1] - m[:, 2, 2],
        1 - m[:, 0, 0] - m[:, 1, 1] + m[:, 2, 2], 1 + m[:, 0, 0] + m[:, 1, 1] + m[:, 2, 2]], 1)
    k = t.argmax(1)
    r = np.sqrt(np.maximum(t[np.arange(len(m)), k], 1e-12)) * 2
    q = np.empty((len(m), 4))
    a, b, c = (m[:, 2, 1] - m[:, 1, 2]) / r, (m[:, 0, 2] - m[:, 2, 0]) / r, (m[:, 1, 0] - m[:, 0, 1]) / r
    xy, xz, yz = (m[:, 0, 1] + m[:, 1, 0]) / r, (m[:, 0, 2] + m[:, 2, 0]) / r, (m[:, 1, 2] + m[:, 2, 1]) / r
    options = np.stack([
        np.stack([r / 4, xy, xz, a], 1), np.stack([xy, r / 4, yz, b], 1),
        np.stack([xz, yz, r / 4, c], 1), np.stack([a, b, c, r / 4], 1)], 1)
    q = options[np.arange(len(m)), k]
    return normalize(q).reshape(*shape, 4)


def to_matrix(q):
    q = np.asarray(q, float)
    basis = np.eye(3)
    return np.stack([rotate(q, np.broadcast_to(basis[i], q.shape[:-1] + (3,))) for i in range(3)], -1)


def look(forward, up):
    """Rotation whose +Y axis is forward and whose +Z is as near as possible to up."""
    y = normalize(np.asarray(forward, float))
    x = normalize(np.cross(y, np.broadcast_to(np.asarray(up, float), y.shape)))
    z = np.cross(x, y)
    return from_matrix(np.stack([x, y, z], -1))


def smooth_sign(q):
    """Flip signs along axis 0 so that neighbouring keys take the short way round."""
    q = np.array(q, float)
    for i in range(1, len(q)):
        flip = np.sum(q[i] * q[i - 1], -1, keepdims=True) < 0
        q[i] = np.where(flip, -q[i], q[i])
    return q
