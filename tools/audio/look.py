#!/usr/bin/env python3
"""Look at sounds: a sheet of spectrograms (log frequency) with waveforms, and the numbers beside them.

    look.py OUT.png FILE [FILE ...] [--grid 3.6]      --grid draws bar lines every so many seconds
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from scipy import signal

from lib.core import SR, load, loudness, mono, to_db, true_peak


def draw(ax, x, title, grid=None):
    m = mono(x)
    nper = 4096 if len(m) > SR * 3 else 1024
    f, t, s = signal.spectrogram(m, SR, nperseg=nper, noverlap=nper * 3 // 4 if len(m) < SR * 40 else nper // 4, mode="magnitude")
    hz = np.geomspace(28, 16000, 260)
    d = to_db(np.stack([np.interp(hz, f, s[:, k]) for k in range(0, s.shape[1], max(1, s.shape[1] // 1200))], 1))
    ax.imshow(d, origin="lower", aspect="auto", extent=[0, len(m) / SR, 0, 1], cmap="magma", vmin=d.max() - 75, vmax=d.max())
    ticks = [55, 110, 220, 440, 880, 1760, 3520, 7040, 14080]
    ax.set_yticks([np.log(k / 28) / np.log(16000 / 28) for k in ticks], [str(k) for k in ticks], fontsize=5)
    w = m[:: max(1, len(m) // 2000)]
    ax.plot(np.linspace(0, len(m) / SR, len(w)), 0.9 + 0.1 * w / (np.abs(w).max() + 1e-9), lw=0.3, color="w")
    if grid:
        for k in np.arange(0, len(m) / SR, grid):
            ax.axvline(k, color="c", lw=0.25, alpha=0.6)
    ax.set_title(f"{title}  {len(m) / SR:.1f}s {loudness(x):.1f}LUFS {true_peak(x):.1f}dB", fontsize=6, pad=2)
    ax.tick_params(labelsize=5, length=2)


def main():
    a = sys.argv[1:]
    grid = None
    if "--grid" in a:
        k = a.index("--grid")
        grid = float(a[k + 1])
        del a[k : k + 2]
    out, files = a[0], a[1:]
    cols = 1 if len(files) < 3 else 2 if len(files) < 7 else 4
    rows = -(-len(files) // cols)
    fig, axes = plt.subplots(rows, cols, figsize=(14 if cols > 1 else 12, max(2.2 * rows, 3)), squeeze=False)
    for ax in axes.flat:
        ax.axis("off")
    for ax, f in zip(axes.flat, files):
        ax.axis("on")
        draw(ax, load(f), Path(f).stem, grid)
    fig.tight_layout(pad=0.4)
    fig.savefig(out, dpi=110)


if __name__ == "__main__":
    main()
