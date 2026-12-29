"""Judge a take without ears: words, pace, pitch, clipped ends, clicks and holes."""

from __future__ import annotations

import re
from difflib import SequenceMatcher
from functools import lru_cache

import numpy as np
from scipy.signal import resample_poly

NUMBERS = {"0": "zero", "1": "one", "2": "two", "3": "three", "4": "four", "5": "five", "6": "six", "7": "seven", "8": "eight", "9": "nine", "10": "ten",
           "20": "twenty", "24": "twenty four", "25": "twenty five", "30": "thirty", "40": "forty", "46": "forty six", "100": "hundred", "250": "two hundred and fifty",
           "1320": "one thousand three hundred and twenty", "1000": "thousand", "100000": "hundred thousand", "1000000": "million"}
# How a recogniser is likely to spell our invented names.
SAME = [(r"\b(nah|na|nar|nanny|narni|nani|nanee|nah ?nee|nahny|nonny|naani|nani's|nanis)( nee| knee)?\b", "naani"),
        (r"\b(meer|mere|mir|mear|near|mia|meir|mira)[ -]?(dath|death|dat|duff|darth|that|deth|doth|dith)\b|\bmirdath\b|\bmeredith\b", "mirdath"),
        (r"\b(redoubt|redoute|re doubt|ridout|rideout|redout|re-?dowt|ree ?dowt|redoubts|we doubt|read out)\b", "redoubt"),
        (r"\b(discos|diskos|discus|disco's|discoss|dis cos|discuss|disc os|disc oss)\b", "diskos"), (r"\bcorin|corinne|korin|corrin\b", "corin"),
        (r"\bson\b", "sun"), (r"\bok\b", "okay"), (r"\bgrey\b", "gray"), (r"\bkilometre", "kilometer"), (r"\bcolour", "color"), (r"\banyone\b", "anybody"), (r"\bhmm+\b|\bmm+\b|\bhm\b", "mm")]


@lru_cache(maxsize=3)
def whisper(size="small.en"):
    import os

    from faster_whisper import WhisperModel

    return WhisperModel(size, device="cpu", compute_type="int8", cpu_threads=1, download_root=os.path.join(os.environ.get("NOCT_MODELS", "models"), "whisper"))


def plain(s: str) -> str:
    s = s.lower().replace("’", "'").replace(",000", "000").replace("—", " ").replace("-", " ")
    s = re.sub(r"\d+", lambda m: NUMBERS.get(m[0], m[0]), s)
    s = re.sub(r"[^a-z' ]", " ", s)
    s = re.sub(r"\s+", " ", s).strip()
    for a, b in SAME:
        s = re.sub(a, b, s)
    return re.sub(r"[']", "", s)


def hear(x: np.ndarray, sr: int, size="small.en", prompt="Naani, Mirdath, the Redoubt, the Diskos."):
    g = np.gcd(sr, 16000)
    y = resample_poly(x, 16000 // g, sr // g).astype(np.float32)
    y = np.concatenate([np.zeros(4800, np.float32), y, np.zeros(8000, np.float32)])
    segs, _ = whisper(size).transcribe(y, language="en", beam_size=4, word_timestamps=True, initial_prompt=prompt, condition_on_previous_text=False)
    words = [(w.word.strip(), w.start - 0.3, w.end - 0.3, w.probability) for s in segs for w in s.words]
    return " ".join(w[0] for w in words), words


def pitch(x, sr, lo=60, hi=500):
    import pyworld as pw

    f0, t = pw.dio(x.astype(np.float64), sr, f0_floor=lo, f0_ceil=hi, frame_period=10)
    return pw.stonemask(x.astype(np.float64), f0, t, sr)


def envelope(x, sr, ms=10):
    k = int(sr * ms / 1000)
    m = len(x) // k
    return 20 * np.log10(np.sqrt((x[: m * k].reshape(m, k) ** 2).mean(axis=1)) + 1e-6)


def closeness(text, said) -> float:
    a, b = plain(text), plain(said)
    match = SequenceMatcher(None, a.split(), b.split(), autojunk=False).ratio()
    loose = SequenceMatcher(None, a.replace(" ", ""), b.replace(" ", ""), autojunk=False).ratio()
    return max(match, loose if loose > 0.93 else 0)


def judge(x: np.ndarray, sr: int, text: str, hz=(110, 230)) -> dict:
    """hz is the range in which this speaker's voice usually lies."""
    # The small ear first; the better one only when the first is not satisfied.
    said, words = hear(x, sr, "base.en")
    if closeness(text, said) < 0.96:
        again = hear(x, sr, "small.en")
        if closeness(text, again[0]) >= closeness(text, said):
            said, words = again
    a, match = plain(text), closeness(text, said)
    e = envelope(x, sr)
    top = np.percentile(e, 95)
    live = np.nonzero(e > top - 38)[0]
    s, z = (live[0], live[-1]) if len(live) else (0, len(e) - 1)
    f0 = pitch(x, sr, hz[0] * 0.55, hz[1] * 2.1)
    v = f0[f0 > 0]
    quiet = e < top - 40
    run = best = 0
    for q in quiet[s:z]:
        run = run + 1 if q else 0
        best = max(best, run)
    d = np.abs(np.diff(x))
    click = float(d.max() / (np.percentile(d, 99.9) + 1e-9))
    return {
        "said": said, "match": round(match, 3), "seconds": round(len(x) / sr, 2), "from": s / 100, "to": (z + 1) / 100,
        "wps": round(len(a.split()) / max((z - s) / 100, 0.2), 2), "hz": round(float(np.median(v)), 1) if len(v) else 0,
        "semis": round(float(12 * np.log2(np.percentile(v, 95) / np.percentile(v, 5))), 1) if len(v) > 10 else 0,
        "voiced": round(len(v) / max(1, (z - s)), 2), "gap": best / 100, "click": round(click, 1), "sure": round(float(np.mean([w[3] for w in words])) if words else 0, 2),
        "tail": round(float(e[-3:].mean() - top), 1), "words": [(w, round(p, 2), round(q, 2)) for w, p, q, _ in words]}
