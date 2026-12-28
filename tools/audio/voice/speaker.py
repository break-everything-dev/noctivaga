"""Is it the same person? Speaker embeddings (WeSpeaker ResNet34, run locally) as a tuning fork."""

from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.signal import resample_poly


@lru_cache(maxsize=1)
def _net():
    import onnxruntime as ort

    o = ort.SessionOptions()
    o.intra_op_num_threads = 1
    return ort.InferenceSession(str(Path(os.environ.get("NOCT_MODELS", "models")) / "spk.onnx"), o, providers=["CPUExecutionProvider"])


@lru_cache(maxsize=1)
def _mel():
    f = lambda hz: 1127 * np.log(1 + hz / 700)
    edges = np.linspace(f(20), f(8000), 82)
    bins = f(np.arange(257) * 16000 / 512)
    return np.stack([np.clip(np.minimum((bins - a) / (b - a), (c - bins) / (c - b)), 0, None) for a, b, c in zip(edges, edges[1:], edges[2:])])


def embed(x: np.ndarray, sr: int) -> np.ndarray:
    g = np.gcd(sr, 16000)
    y = resample_poly(x, 16000 // g, sr // g) * 32768
    k = 1 + max(0, (len(y) - 400) // 160)
    fr = np.stack([y[i * 160 : i * 160 + 400] for i in range(k) if i * 160 + 400 <= len(y)])
    live = np.sqrt((fr**2).mean(axis=1))
    fr = fr[live > live.max() * 0.02]
    fr = fr - fr.mean(axis=1, keepdims=True)
    fr = np.concatenate([fr[:, :1] * 0.03, fr[:, 1:] - 0.97 * fr[:, :-1]], 1) * np.hamming(400)
    p = np.abs(np.fft.rfft(fr, 512)) ** 2
    m = np.log(np.maximum(p @ _mel().T, 1.19e-7)).astype(np.float32)
    m -= m.mean(axis=0)
    e = _net().run(None, {_net().get_inputs()[0].name: m[None]})[0][0]
    return e / np.linalg.norm(e)


def alike(a: np.ndarray, b: np.ndarray) -> float:
    return float(a @ b)
