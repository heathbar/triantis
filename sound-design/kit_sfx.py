#!/usr/bin/env python3
"""Placeholders for the alternate kits, until there are real sounds. Writes
straight into assets/.

python3 sound-design/kit_sfx.py
"""

import wave
from pathlib import Path

import numpy as np

SR = 48000
ASSETS = Path(__file__).resolve().parent.parent / "assets" / "weapons"
rng = np.random.default_rng(7)


def lowpass(x, freq):
    a = np.exp(-2 * np.pi * freq / SR)
    out = np.empty_like(x)
    y = 0.0
    for i, v in enumerate(x):
        y = (1 - a) * v + a * y
        out[i] = y
    return out


def slam():
    t = np.arange(int(0.5 * SR)) / SR
    sweep = 95 * np.exp(-t / 0.05) + 42
    body = np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.exp(-t / 0.11)
    grit = lowpass(rng.normal(size=t.size), 900) * np.exp(-t / 0.07) * 5
    clank = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, d in
                ((1130, 0.05), (1730, 0.035), (2410, 0.02))) * 0.12
    return body + grit * 0.5 + clank


def highpass(x, freq):
    return x - lowpass(x, freq)


def ring(partials, t):
    return sum(a * np.sin(2 * np.pi * f * t + i) * np.exp(-t / d) for i, (f, d, a) in enumerate(partials))


def flashbang():
    t = np.arange(int(1.1 * SR)) / SR
    crack = highpass(rng.normal(size=t.size), 1200) * np.exp(-t / 0.03) * 1.6
    thump = np.sin(2 * np.pi * np.cumsum(130 * np.exp(-t / 0.04) + 48) / SR) * np.exp(-t / 0.09)
    whine = np.sin(2 * np.pi * 4150 * t) * np.minimum(t / 0.05, 1) * np.exp(-t / 0.32) * 0.16
    return crack + thump + whine


def coolant_flush():
    t = np.arange(int(1.3 * SR)) / SR
    hiss = highpass(rng.normal(size=t.size), 2600) * np.minimum(t / 0.015, 1) * np.exp(-t / 0.4)
    body = lowpass(rng.normal(size=t.size), 700) * np.exp(-t / 0.16) * 4
    return hiss * (1 + 0.25 * np.sin(2 * np.pi * 23 * t)) + body


def turret_clang():
    t = np.arange(int(0.45 * SR)) / SR
    tap = highpass(rng.normal(size=t.size), 2000) * np.exp(-t / 0.004)
    return tap + ring([(820, 0.12, 0.8), (1370, 0.09, 0.6), (2210, 0.06, 0.5), (3480, 0.04, 0.3)], t)


def crossbow():
    t = np.arange(int(0.35 * SR)) / SR
    twang = ring([(185, 0.07, 1.0), (372, 0.05, 0.6), (561, 0.035, 0.4)], t) * (1 + 0.4 * np.sin(2 * np.pi * 31 * t))
    clack = highpass(rng.normal(size=t.size), 1500) * np.exp(-t / 0.007) * 0.9
    air = highpass(rng.normal(size=t.size), 900) * np.exp(-((t - 0.05) / 0.035) ** 2) * 0.22
    return twang + clack + air


def throwing_knives():
    t = np.arange(int(0.24 * SR)) / SR
    out = np.zeros(t.size)
    for at, freq in ((0.02, 1500), (0.045, 1900), (0.07, 2300)):
        out += highpass(rng.normal(size=t.size), freq) * np.exp(-((t - at) / 0.018) ** 2)
    return out + ring([(5200, 0.03, 0.12), (6700, 0.02, 0.08)], t)


def save(name, x):
    x = np.tanh(x * 1.2)
    x = (x / np.abs(x).max() * 0.85 * 32767).astype("<i2")
    with wave.open(str(ASSETS / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(x.tobytes())


save("equipment/grapple_slam.wav", slam())
save("equipment/flashbang.wav", flashbang())
save("equipment/coolant_flush.wav", coolant_flush())
save("equipment/turret_clang.wav", turret_clang())
save("guns/crossbow.wav", crossbow())
save("guns/throwing_knives.wav", throwing_knives())
