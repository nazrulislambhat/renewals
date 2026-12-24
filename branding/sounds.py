"""Makes TickPocket's notification sounds from scratch.

python3 branding/sounds.py   (needs numpy and ffmpeg)
Every sound is synthesised here, so there is nothing to license.
"""
import pathlib
import subprocess

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).parent.parent / "android_overlay/res/raw"


def note(freq, length, partials, attack=0.003):
    """A struck note: each partial is (times the pitch, loudness, fade in s)."""
    t = np.arange(int(length * RATE)) / RATE
    wave = sum(a * np.sin(2 * np.pi * freq * k * t) * np.exp(-t / d) for k, a, d in partials)
    return wave * np.minimum(t / attack, 1)


def noise(length, low, high, seed):
    """A band of noise, for paper and wood."""
    n = int(length * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    s = np.fft.rfft(np.random.default_rng(seed).normal(size=n))
    s *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def mix(length, *parts):
    out = np.zeros(int(length * RATE))
    for at, x in parts:
        i = int(at * RATE)
        x = x[: len(out) - i]
        out[i : i + len(x)] += x
    return out


def room(x, wet=0.16):
    """A small room: a handful of soft, darkening echoes."""
    out = x.copy()
    for k, ms in enumerate((23, 37, 53, 71, 97, 131)):
        d = int(ms * RATE / 1000)
        e = np.convolve(x, np.ones(6 + 5 * k) / (6 + 5 * k), "same")
        out[d:] += e[:-d] * wet * 0.8**k
    return out


CUP = [(1, 1, 0.42), (2.01, 0.32, 0.26), (2.76, 0.34, 0.16), (5.4, 0.12, 0.06)]
BAR = [(1, 1, 0.26), (3.93, 0.3, 0.07), (9.2, 0.1, 0.02)]
GLASS = [(1, 1, 0.75), (2.32, 0.45, 0.45), (4.25, 0.2, 0.2), (6.63, 0.08, 0.1)]
SOFT = [(1, 1, 0.5), (2, 0.22, 0.3), (3, 0.08, 0.15)]


def tick(freq, seed):
    t = np.arange(int(0.09 * RATE)) / RATE
    wood = np.sin(2 * np.pi * freq * t) * np.exp(-t / 0.013)
    return wood + 0.5 * noise(0.09, 1500, 6000, seed) * np.exp(-t / 0.004)


def page():
    t = np.arange(int(0.42 * RATE)) / RATE
    lift = np.exp(-(((t - 0.13) / 0.075) ** 2)) + 0.75 * np.exp(-(((t - 0.29) / 0.035) ** 2))
    grain = 0.65 + 0.35 * np.sin(2 * np.pi * 47 * t + 3 * np.sin(2 * np.pi * 9 * t))
    return noise(0.42, 900, 6500, 4) * lift * grain


SOUNDS = {
    # Two taps on a porcelain cup, the second higher.
    "porcelain": mix(1.5, (0, note(1046.5, 1.4, CUP)), (0.15, 0.9 * note(1568, 1.3, CUP))),
    # A sheet lifts and lands, with one low note under it.
    "page": mix(1.3, (0, 0.8 * page()), (0.29, 0.6 * note(587.3, 1, SOFT))),
    # Tick, tock.
    "clock": mix(1.0, (0, tick(1900, 1)), (0.24, 0.9 * tick(1400, 2)), (0.48, tick(1900, 1)), (0.72, 0.9 * tick(1400, 2))),
    "marimba": mix(1.4, *((i * 0.12, note(f, 1, BAR)) for i, f in enumerate((523.3, 659.3, 784)))),
    "glass": mix(2.0, (0, note(1318.5, 2, GLASS, 0.002))),
    # Slow and quiet, for early reminders.
    "morning": mix(2.4, *((i * 0.26, note(f, 1.6, SOFT, 0.03)) for i, f in enumerate((392, 493.9, 587.3, 784)))),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, x in SOUNDS.items():
        x = room(x)
        fade = int(0.15 * RATE)
        x[-fade:] *= np.linspace(1, 0, fade)
        # Equally loud to the ear, as far as peaks allow.
        loud = np.sqrt(np.sort(np.convolve(x**2, np.ones(4410) / 4410, "same"))[-4410:].mean())
        x *= min(0.2 / loud, 0.89 / np.abs(x).max())
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
             "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"tone_{name}.ogg")],
            input=x.astype("<f4").tobytes(), check=True,
        )
        print(name, f"{len(x) / RATE:.1f}s peak {np.abs(x).max():.2f}")
