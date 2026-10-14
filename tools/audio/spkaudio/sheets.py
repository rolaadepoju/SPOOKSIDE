"""Spectrogram contact sheets: one PNG per category so a reviewer can see the whole family at once."""

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
from scipy import signal  # noqa: E402

from . import SR  # noqa: E402


def _spec(ax, y, title, sub, fmax=16000):
    mono = np.mean(y, axis=1) if y.ndim == 2 else y
    nper = 1024 if len(mono) > 1024 * 4 else 256
    f, t, s = signal.spectrogram(mono, SR, nperseg=nper, noverlap=nper * 3 // 4, scaling="spectrum")
    s = 10 * np.log10(s + 1e-14)
    ax.pcolormesh(t, f, s, vmin=np.max(s) - 80, vmax=np.max(s), cmap="magma", shading="auto")
    ax.set_ylim(40, fmax)
    ax.set_yscale("log")
    ax.set_yticks([100, 500, 1000, 4000, 10000])
    ax.set_yticklabels(["100", "500", "1k", "4k", "10k"], fontsize=5, color="#bbb")
    ax.tick_params(axis="x", labelsize=5, colors="#bbb")
    ax.axhspan(500, 4000, color="#3cc", alpha=0.06)
    env = np.abs(mono)
    hop = max(1, len(env) // 400)
    env = np.max(env[: len(env) // hop * hop].reshape(-1, hop), axis=1)
    ax2 = ax.twinx()
    ax2.plot(np.arange(len(env)) * hop / SR, env, color="#9fe", lw=0.5, alpha=0.8)
    ax2.set_ylim(0, 1)
    ax2.set_yticks([])
    ax.set_title(title, fontsize=6.5, color="#eee", loc="left", pad=2)
    ax.text(0.99, 0.03, sub, transform=ax.transAxes, fontsize=5, color="#eee", ha="right", va="bottom")


def contact_sheet(items, path, title, cols=4):
    """items: [(label, signal, metrics)]"""
    rows = int(np.ceil(len(items) / cols))
    fig, axes = plt.subplots(rows, cols, figsize=(cols * 3.2, rows * 1.75), facecolor="#16121c", squeeze=False)
    for ax in axes.flat:
        ax.set_facecolor("#16121c")
        ax.axis("off")
    for ax, (label, y, m) in zip(axes.flat, items):
        ax.axis("on")
        sub = f"{m['duration_s']:.2f}s  pk {m['true_peak_dbtp']:.1f}  M {m['lufs_m_max']:.1f}  ph {m['phone']:.2f}"
        _spec(ax, y, label, sub)
    fig.suptitle(title, color="#f5d9a8", fontsize=10, x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0, 1, 0.97))
    path.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(path, dpi=130, facecolor=fig.get_facecolor())
    plt.close(fig)
