"""Speech engines, run locally through llama.cpp's `llama-server` (MIT).

VoxCPM2 (Apache-2.0) invents voices from a written description and then speaks in them with
directions; ZONOS3-Mini (Apache-2.0) is several times faster and copies a voice we invented.
One thread is deliberate: on shared cores two threads spend most of their time waiting.
"""

from __future__ import annotations

import base64
import io
import json
import os
import subprocess
import time
import urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

LLAMA = Path(os.environ.get("NOCT_LLAMA", "llama.cpp/build/bin/llama-server"))
MODELS = Path(os.environ.get("NOCT_MODELS", "models"))
FILES = {
    "voxcpm2": ("VoxCPM2-Q4.gguf", "mmproj-VoxCPM2-Q8.gguf"),
    "zonos3": ("ZONOS3-Mini-Q8_0.gguf", "mmproj-ZONOS3-Mini-F32.gguf"),
}

NEEDS = {"voxcpm2": 2.4, "zonos3": 2.2}  # GB resident; the shared machine allows 2.5


def free_memory() -> float:
    """Gigabytes that could be used without pushing anybody else out."""
    return next(int(l.split()[1]) for l in open("/proc/meminfo") if l.startswith("MemAvailable")) / 1e6


def wait_for_memory(need: float, every: float = 10.0) -> None:
    """Hold back until there is room: this machine is shared, and speech can wait."""
    while free_memory() < need:
        time.sleep(every)


def _die_with_parent():
    """However this script ends, the server ends too (Linux: PR_SET_PDEATHSIG)."""
    import ctypes
    import signal

    ctypes.CDLL(None).prctl(1, signal.SIGTERM)


class Engine:
    def __init__(self, name: str, port: int = 9931, log: Path | None = None):
        self.name, self.port = name, port
        model, acoustic = (MODELS / f for f in FILES[name])
        wait_for_memory(NEEDS[name] + 0.15)
        out = open(log, "w") if log else subprocess.DEVNULL
        self.proc = subprocess.Popen(
            [str(LLAMA), "-m", str(model), "-mm", str(acoustic), "-t", "1", "-tb", "1", "-np", "1", "-c", "768", "-b", "256", "-ub", "256", "--load-mode", "none",
             "--cache-ram", "0", "--host", "127.0.0.1", "--port", str(port), "--no-warmup"],
            stdout=out, stderr=subprocess.STDOUT, preexec_fn=_die_with_parent)
        for _ in range(300):
            try:
                urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=2)
                return
            except Exception:
                if self.proc.poll() is not None:
                    raise SystemExit(f"{name} did not start; see {log}")
                time.sleep(1)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.proc.terminate()
        self.proc.wait()

    def say(self, text: str, ref: bytes | None = None, seed: int = 1, steps: int = 0, **extra) -> tuple[np.ndarray, int]:
        body = dict(input=text, seed=seed, **extra)
        if steps:
            body["flow_steps"] = steps
        if ref:
            body["speaker_ref_b64"] = base64.b64encode(ref).decode()
        r = urllib.request.Request(f"http://127.0.0.1:{self.port}/tts", json.dumps(body).encode(), {"Content-Type": "application/json"})
        x, sr = sf.read(io.BytesIO(urllib.request.urlopen(r, timeout=1800).read()), dtype="float32")
        return (x if x.ndim == 1 else x.mean(axis=1)), sr

    def usage(self) -> tuple[float, float]:
        """CPU seconds and resident gigabytes so far."""
        f = open(f"/proc/{self.proc.pid}/stat").read().split()
        rss = next(int(l.split()[1]) for l in open(f"/proc/{self.proc.pid}/status") if l.startswith("VmRSS"))
        return (int(f[13]) + int(f[14])) / os.sysconf("SC_CLK_TCK"), rss / 1e6
