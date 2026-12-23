#!/usr/bin/env python3
"""Synthesizes the gun shot sounds and the Tesla Coil's zap from scratch (no
samples): every sound is built from noise, sine sweeps and resonating "metal"
modes, then put out in the open (outdoors(): the report, its bounce off the
ground, and only far-off terrain answering, quietly and late). Nothing here is
recorded or derived from anyone else's audio, so the results are ours to ship.

    python3 sound-design/gun_sfx.py            # writes sound-design/out/<name>.wav
    python3 sound-design/gun_sfx.py --install  # ...and copies each over the
                                               # game's file (SOUNDS: where)
    python3 sound-design/gun_sfx.py pistol smg # only these

Each file is levelled so its first 150 ms (the bang) is as loud as the sound
it replaced (SOUNDS: rms150), so the game's volumes for them still fit; one
too peaky for that under -1 dBFS comes out quieter, and the script says how
much louder the game should play it.
Output: 48 kHz, 16-bit stereo.
"""

import shutil
import sys
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 48000
HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
ASSETS = HERE.parent / "assets" / "weapons"


# --- Building blocks ------------------------------------------------------------

def secs(n):
    return np.arange(n) / SR


def silence(dur):
    return np.zeros(int(dur * SR))


def sos(kind, freq, order=2):
    return signal.butter(order, freq, btype=kind, fs=SR, output="sos")


def filt(x, kind, freq, order=2):
    return signal.sosfilt(sos(kind, freq, order), x)


def decay(n, tau, attack=0.0005):
    """Exponential decay over n samples (time constant tau s), with a short
    linear attack so nothing starts with a click it didn't mean to."""
    t = secs(n)
    env = np.exp(-t / tau)
    a = max(1, int(attack * SR))
    env[:a] *= np.linspace(0.0, 1.0, a)
    return env


def place(dst, src, at, gain=1.0):
    """Adds src into dst starting at `at` seconds (dst grows if needed)."""
    i = int(at * SR)
    end = i + len(src)
    if end > len(dst):
        dst = np.concatenate([dst, np.zeros(end - len(dst))])
    dst[i:end] += src * gain
    return dst


def shelf(x, freq, gain_db):
    """High shelf: everything above `freq` up by `gain_db`."""
    return x + (10 ** (gain_db / 20) - 1) * filt(x, "highpass", freq)


def norm(x):
    return x / (np.max(np.abs(x)) + 1e-12)


def soft_clip(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def sweep(f0, f1, dur, curve=4.0):
    """A sine falling from f0 to f1 Hz, fast at first (exponential glide)."""
    t = secs(int(dur * SR))
    f = f1 + (f0 - f1) * np.exp(-t * curve / dur)
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def modes(rng, freqs, taus, dur, gains=None, jitter=0.01):
    """A struck piece of metal: decaying sines at inharmonic frequencies."""
    n = int(dur * SR)
    t = secs(n)
    out = np.zeros(n)
    gains = gains or [1.0] * len(freqs)
    for f, tau, g in zip(freqs, taus, gains):
        f *= 1.0 + rng.uniform(-jitter, jitter)
        out += g * np.sin(2 * np.pi * f * t + rng.uniform(0, 2 * np.pi)) * np.exp(-t / tau)
    return out


# --- Layers ---------------------------------------------------------------------

def crack(rng, dur=0.004, hp=2500.0, n_wave=False):
    """The first instant: a bright broadband snap. n_wave adds the sharp
    +/- pressure pulse of a supersonic bullet."""
    n = int(dur * SR)
    x = rng.standard_normal(n) * decay(n, dur / 3.0, attack=0.0001)
    x = filt(x, "highpass", hp)
    if n_wave:
        w = int(0.0007 * SR)
        pulse = np.concatenate([np.linspace(1, -1, w), np.linspace(-1, 0, w // 3)])
        x[: len(pulse)] += pulse * 1.4
    return x


def pink(rng, n, tilt=1.0):
    """Noise falling off by `tilt` x 3 dB an octave (1 = pink, 2 = brown):
    weighted to the lows like a real blast, not hissy like white noise."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    spec /= (f / 100.0) ** (tilt / 2.0)
    x = np.fft.irfft(spec, n)
    return x / (np.std(x) + 1e-12)


def blast(rng, lo, hi, tau, dur, drive=3.0, tilt=1.0):
    """The muzzle blast: band-limited pink noise with a fast decay, driven
    hot."""
    n = int(dur * SR)
    x = pink(rng, n, tilt)
    x = filt(x, "bandpass", [lo, hi])
    x *= decay(n, tau, attack=0.0004)
    x /= np.max(np.abs(x)) + 1e-9
    return soft_clip(x, drive)


def body(rng, lo, hi, tau, dur, drive=2.5):
    """The gun's weight: a driven burst of low-mid noise under the blast."""
    n = int(dur * SR)
    x = filt(rng.standard_normal(n), "bandpass", [lo, hi], order=3)
    x *= decay(n, tau, attack=0.0008)
    x /= np.max(np.abs(x)) + 1e-9
    return soft_clip(x, drive)


def sizzle(rng, tau, dur=0.15, lo=1800.0, hi=14000.0):
    """The bright edge of the bang (powder burning off at the muzzle)."""
    n = int(dur * SR)
    x = filt(pink(rng, n, 0.6), "bandpass", [lo, hi])
    x *= decay(n, tau, attack=0.0003)
    return x / (np.max(np.abs(x)) + 1e-9)


def thump(f0, f1, glide, tau, dur):
    """The chest punch: a falling low sine."""
    x = sweep(f0, f1, dur, curve=dur / glide)
    return x * decay(len(x), tau, attack=0.0008)


def boom(rng, cutoff, tau, dur, wobble=0.0):
    """The low rumble after the bang (big guns roll on)."""
    n = int(dur * SR)
    x = filt(rng.standard_normal(n), "lowpass", cutoff, order=4)
    x /= np.max(np.abs(x)) + 1e-9
    env = decay(n, tau, attack=0.004)
    if wobble:
        t = secs(n)
        env *= 1.0 + wobble * np.sin(2 * np.pi * 3.1 * t) * np.sin(2 * np.pi * 0.7 * t + 1.0)
    return x * env


def click(rng, base=2400.0, dur=0.05, tau=0.008, bright=1.0):
    """A small metal part snapping home (slide, bolt, latch)."""
    n = int(dur * SR)
    hit = filt(rng.standard_normal(n), "bandpass", [base * 0.5, min(base * 3.5, 20000)])
    hit *= decay(n, tau * 0.6, attack=0.0002)
    ring = modes(rng, [base, base * 1.53, base * 2.41, base * 3.17], [tau, tau * 0.8, tau * 0.6, tau * 0.4], dur,
                 [1.0, 0.6 * bright, 0.4 * bright, 0.25 * bright])
    return hit * 0.8 + ring * 0.5


def slide(rng, dur=0.07, lo=900.0, hi=5000.0):
    """Metal sliding on metal (a pump or bolt being worked)."""
    n = int(dur * SR)
    x = filt(rng.standard_normal(n), "bandpass", [lo, hi])
    t = secs(n)
    env = np.sin(np.pi * t / (dur)) ** 1.5
    grit = 1.0 + 0.6 * np.sign(np.sin(2 * np.pi * 140 * t + rng.uniform(0, 6)))
    return x * env * grit * 0.5


def casing(rng, at=0.0, bounces=3):
    """A spent brass case hitting the ground and skittering."""
    out = silence(0.6)
    t = at
    gain = 1.0
    for _ in range(bounces):
        ping = modes(rng, [5100, 7350, 9800, 12600], [0.05, 0.035, 0.025, 0.018], 0.12, [1, 0.7, 0.5, 0.3], 0.03)
        out = place(out, ping, t, gain)
        t += rng.uniform(0.06, 0.11) * gain
        gain *= 0.45
    return out


def motor(rng, dur, hz=118.0):
    """An electric motor's buzz (the minigun's spinning barrels)."""
    t = secs(int(dur * SR))
    saw = 2.0 * ((t * hz) % 1.0) - 1.0
    whine = np.sin(2 * np.pi * hz * 6.0 * t)
    x = filt(saw, "bandpass", [180, 2200]) + 0.25 * whine
    env = np.minimum(1.0, t / 0.01) * np.minimum(1.0, (dur - t) / 0.04)
    return x * env


def hiss(rng, dur, tau, lo=3000.0, hi=12000.0):
    """Air escaping (pneumatic tools)."""
    n = int(dur * SR)
    x = filt(rng.standard_normal(n), "bandpass", [lo, hi])
    return x * decay(n, tau, attack=0.006)


# --- Out in the open ------------------------------------------------------------

BOUNCE_GAIN = 0.12


def outdoors(rng, dry, tail=1.0, mix=0.12, cutoff=900.0, gap=0.07, echoes=(), width=0.7):
    """Puts a mono dry shot out in the open, in stereo. No room: just the
    report and its bounce off the ground a few ms later; then nothing is
    near enough to answer until, after `gap` s, far-off terrain and trees
    send back a quiet, dark, rolling tail (`tail` s to die away, `mix` loud,
    nothing above about `cutoff` Hz), and maybe a distinct hillside echo or
    two (delay s, gain, cutoff Hz, pan -1..1). Returns (n, 2)."""
    tail_len = gap + tail + max([e[0] for e in echoes], default=0.0)
    n = len(dry) + int(tail_len * SR)
    x = np.concatenate([dry, np.zeros(n - len(dry))])

    # The ground bounce: a faint, duller copy 3.5 ms behind. Any louder and
    # it combs the shot into a hollow, down-a-pipe tone (2026-12-20: "sounds
    # like a tunnel" at 0.35).
    bounce = int(0.0035 * SR)
    direct = x.copy()
    direct[bounce:] += filt(x, "lowpass", 4000)[:-bounce] * BOUNCE_GAIN
    out = np.zeros((n, 2))
    out[:, 0] += direct
    out[:, 1] += direct

    # The far tail: sparse reflections (velvet noise), smoothed into a low
    # rumble that swells in then dies away. Separate per ear, so it's wide.
    ir_n = int(tail * SR)
    t = secs(ir_n)
    env = 10 ** (-3 * t / tail) * np.minimum(1.0, t / 0.06)
    for ch in range(2):
        taps = (rng.random(ir_n) < 0.004) * np.sign(rng.standard_normal(ir_n))
        ir = filt(taps * env, "lowpass", cutoff, order=4)
        ir = filt(ir, "highpass", 60)
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-9
        ir = np.concatenate([np.zeros(int(gap * SR)), ir])
        out[:, ch] += signal.fftconvolve(x, ir)[:n] * mix

    # Hillside echoes: a late, dark copy of the bang.
    for delay, gain, echo_cut, pan in echoes:
        e = filt(filt(dry, "lowpass", echo_cut, order=4), "highpass", 90)
        i = int(delay * SR)
        m = min(len(e), n - i)
        out[i:i + m, 0] += e[:m] * gain * (1 - pan * width)
        out[i:i + m, 1] += e[:m] * gain * (1 + pan * width)
    return out


def finish(st, target_rms150, fade=0.25):
    """Trims the silent end, fades it, levels the first 150 ms to the old
    file's loudness, and keeps the peak under -1 dBFS."""
    env = np.max(np.abs(st), axis=1)
    peak = env.max()
    above = np.where(env > peak * 10 ** (-70 / 20))[0]
    st = st[: above[-1] + 1] if len(above) else st
    f = min(int(fade * SR), len(st) // 4)
    st[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    head = st[: int(0.15 * SR)]
    rms = np.sqrt(np.mean(head ** 2))
    st *= 10 ** (target_rms150 / 20) / (rms + 1e-12)
    # Too peaky to reach that level under -1 dBFS: quieter, and the game's
    # volume for it goes up to make up (the factor returned).
    limit = 10 ** (-1 / 20)
    peak = np.max(np.abs(st))
    boost = 1.0
    if peak > limit:
        boost = peak / limit
        st /= boost
    return st, boost


# --- The guns -------------------------------------------------------------------

def pistol(rng):
    d = silence(0.5)
    d = place(d, sizzle(rng, 0.012), 0.0003, 0.8)
    d = place(d, crack(rng, 0.003, 2200), 0, 0.52)
    d = place(d, blast(rng, 200, 8000, 0.02, 0.25, 3.0), 0.0005, 0.6)
    d = place(d, body(rng, 160, 650, 0.03, 0.25, 2.8), 0.0, 1.0)
    d = place(d, thump(190, 72, 0.035, 0.035, 0.2), 0.0, 0.7)
    d = place(d, boom(rng, 420, 0.11, 0.6), 0.002, 0.35)
    d = place(d, click(rng, 2900, 0.05, 0.007), 0.055, 0.1)
    d = place(d, casing(rng, 0.0, 3), 0.34, 0.03)
    d = shelf(d, 2500, 6)
    return outdoors(rng, d, tail=1.0, mix=0.036, cutoff=1000, gap=0.07,
                    echoes=[(0.55, 0.012, 900, -0.5)])


def smg(rng):
    d = silence(0.3)
    d = place(d, sizzle(rng, 0.009), 0.0003, 0.56)
    d = place(d, crack(rng, 0.0025, 2600), 0, 0.45)
    d = place(d, blast(rng, 220, 8000, 0.013, 0.15, 3.4), 0.0004, 0.55)
    d = place(d, body(rng, 140, 600, 0.02, 0.15, 3.0), 0.0, 0.8)
    d = place(d, thump(200, 70, 0.025, 0.03, 0.15), 0.0, 1.2)
    d = place(d, boom(rng, 260, 0.07, 0.35), 0.002, 0.6)
    d = place(d, click(rng, 3300, 0.035, 0.005), 0.028, 0.08)
    return outdoors(rng, d, tail=0.7, mix=0.03, cutoff=1000, gap=0.06)


def revolver(rng):
    d = silence(0.8)
    d = place(d, sizzle(rng, 0.015), 0.0003, 0.6)
    d = place(d, crack(rng, 0.004, 1800), 0, 0.52)
    d = place(d, blast(rng, 160, 8000, 0.035, 0.35, 4.0, tilt=1.3), 0.0006, 0.55)
    d = place(d, body(rng, 130, 600, 0.05, 0.35, 3.2), 0.0, 1.0)
    d = place(d, thump(150, 48, 0.07, 0.075, 0.4), 0.0, 1.1)
    d = place(d, boom(rng, 300, 0.16, 0.8, wobble=0.15), 0.003, 0.55)
    # The frame rings a little.
    d = place(d, modes(rng, [1240, 1830, 2960], [0.12, 0.09, 0.06], 0.4, [1, 0.6, 0.35]), 0.002, 0.025)
    return outdoors(rng, d, tail=1.4, mix=0.045, cutoff=800, gap=0.08,
                    echoes=[(0.6, 0.015, 800, -0.6)])


def shotgun(rng):
    d = silence(1.4)
    d = place(d, sizzle(rng, 0.02), 0.0003, 0.9)
    d = place(d, crack(rng, 0.005, 1600), 0, 0.52)
    d = place(d, blast(rng, 120, 8000, 0.055, 0.5, 4.5, tilt=1.1), 0.0008, 0.7)
    d = place(d, body(rng, 120, 700, 0.07, 0.5, 3.5), 0.0, 0.9)
    d = place(d, thump(115, 40, 0.1, 0.095, 0.55), 0.0, 1.2)
    d = place(d, boom(rng, 260, 0.3, 1.4, wobble=0.25), 0.004, 0.8)
    # Pump: back, then forward.
    d = place(d, slide(rng, 0.075, 700, 4200), 0.40, 0.06)
    d = place(d, click(rng, 1700, 0.06, 0.012, 0.7), 0.47, 0.11)
    d = place(d, slide(rng, 0.06, 800, 4500), 0.54, 0.05)
    d = place(d, click(rng, 2100, 0.06, 0.01, 0.8), 0.60, 0.13)
    d = shelf(d, 2500, 3.5)
    return outdoors(rng, d, tail=1.8, mix=0.054, cutoff=700, gap=0.08,
                    echoes=[(0.65, 0.021, 700, -0.4), (1.3, 0.009, 500, 0.6)])


def assault_rifle(rng):
    d = silence(0.4)
    d = place(d, sizzle(rng, 0.011), 0.0003, 0.6)
    d = place(d, crack(rng, 0.003, 2800, n_wave=True), 0, 0.45)
    d = place(d, blast(rng, 200, 8000, 0.02, 0.22, 3.6), 0.0004, 0.6)
    d = place(d, body(rng, 120, 520, 0.028, 0.22, 3.0), 0.0, 0.8)
    d = place(d, thump(160, 55, 0.045, 0.045, 0.22), 0.0, 1.1)
    d = place(d, boom(rng, 340, 0.12, 0.55), 0.002, 0.45)
    d = place(d, click(rng, 2500, 0.04, 0.006), 0.038, 0.08)
    return outdoors(rng, d, tail=1.2, mix=0.039, cutoff=900, gap=0.07,
                    echoes=[(0.6, 0.012, 850, 0.5)])


def sniper(rng):
    d = silence(1.6)
    d = place(d, sizzle(rng, 0.022), 0.0003, 1.2)
    d = place(d, crack(rng, 0.004, 3000, n_wave=True), 0, 0.9)
    d = place(d, blast(rng, 160, 8000, 0.04, 0.45, 4.5), 0.0006, 0.7)
    d = place(d, body(rng, 110, 500, 0.05, 0.45, 3.0), 0.0, 0.7)
    d = place(d, thump(105, 34, 0.12, 0.11, 0.6), 0.0, 1.3)
    d = place(d, boom(rng, 220, 0.4, 1.8, wobble=0.35), 0.006, 0.85)
    # Bolt: up, back, forward, down.
    d = place(d, click(rng, 1900, 0.05, 0.008, 0.6), 0.62, 0.07)
    d = place(d, slide(rng, 0.07, 900, 5000), 0.66, 0.04)
    d = place(d, click(rng, 2300, 0.05, 0.009, 0.8), 0.74, 0.09)
    d = place(d, slide(rng, 0.06, 1000, 5200), 0.82, 0.04)
    d = place(d, click(rng, 2600, 0.05, 0.01, 0.9), 0.89, 0.11)
    d = place(d, click(rng, 1800, 0.04, 0.007, 0.5), 0.97, 0.06)
    d = shelf(d, 2500, 5)
    return outdoors(rng, d, tail=2.4, mix=0.06, cutoff=650, gap=0.09,
                    echoes=[(0.8, 0.027, 650, -0.6), (1.6, 0.012, 450, 0.5)])


def minigun(rng):
    d = silence(0.25)
    d = place(d, sizzle(rng, 0.01), 0.0003, 0.76)
    d = place(d, crack(rng, 0.002, 2800), 0, 0.33)
    d = place(d, blast(rng, 220, 8000, 0.012, 0.12, 3.2), 0.0003, 0.55)
    d = place(d, body(rng, 170, 650, 0.018, 0.12, 3.0), 0.0, 1.0)
    d = place(d, thump(220, 95, 0.02, 0.02, 0.1), 0.0, 0.7)
    d = place(d, boom(rng, 320, 0.06, 0.25), 0.002, 0.35)
    # Held down, the overlapping buzzes blur into the spinning barrels' whir.
    d = place(d, motor(rng, 0.13), 0.0, 0.06)
    d = shelf(d, 2500, 3)
    return outdoors(rng, d, tail=0.6, mix=0.024, cutoff=1000, gap=0.06)


def rivet_gun(rng):
    d = silence(0.5)
    d = place(d, sizzle(rng, 0.01), 0.0003, 0.6)
    # Pneumatic punch, then the rivet ringing off metal and air venting.
    d = place(d, thump(95, 42, 0.03, 0.045, 0.25), 0.0, 1.3)
    d = place(d, blast(rng, 90, 900, 0.018, 0.12, 2.0, tilt=1.5), 0.0, 0.5)
    d = place(d, crack(rng, 0.003, 3500), 0.0, 0.45)
    # The ring sits low and dies fast so it doesn't grate when fired nonstop.
    d = place(d, modes(rng, [1180, 1860, 2880, 3860], [0.045, 0.032, 0.022, 0.015], 0.2,
                       [1.0, 0.65, 0.35, 0.2]), 0.004, 0.08)
    d = place(d, hiss(rng, 0.3, 0.07), 0.012, 0.2)
    d = place(d, click(rng, 1500, 0.05, 0.01, 0.5), 0.09, 0.08)
    return outdoors(rng, d, tail=0.6, mix=0.024, cutoff=1200, gap=0.06)


def tesla(rng):
    """The Tesla Coil's zap: a crack as the arc strikes, snaps as it jumps on
    to the next enemies, a hot buzzing crackle, then sparks dying off."""
    dur = 0.9
    n = int(dur * SR)
    t = secs(n)
    d = silence(dur)
    d = place(d, crack(rng, 0.004, 1500), 0.0, 1.0)
    d = place(d, sizzle(rng, 0.025, 0.25, 1500, 16000), 0.0, 0.7)
    d = place(d, thump(170, 70, 0.02, 0.03, 0.12), 0.0, 0.45)
    for at, gain in [(0.035, 0.6), (0.075, 0.45), (0.12, 0.35)]:
        d = place(d, crack(rng, 0.003, 2000), at + rng.uniform(-0.008, 0.008), gain)
    # Crackle: sparks dense at the strike, thinning out.
    rate = 1400 * np.exp(-t / 0.1) + 90 * np.exp(-t / 0.45)
    impulses = (rng.random(n) < rate / SR) * rng.uniform(0.2, 1.0, n) * np.sign(rng.standard_normal(n))
    k_n = int(0.0015 * SR)
    kernel = rng.standard_normal(k_n) * decay(k_n, 0.0004, 0.00005)
    sparks = filt(np.convolve(impulses, kernel)[:n], "highpass", 1200)
    sparks = norm(sparks) * decay(n, 0.3, 0.001)
    # The arc's buzz: a rough, wavering 140 Hz saw, sputtering.
    f = 140.0 * (1.0 + 0.04 * norm(filt(rng.standard_normal(n), "lowpass", 25)))
    saw = 2.0 * ((np.cumsum(f) / SR) % 1.0) - 1.0
    sputter = 0.55 + 0.45 * np.abs(norm(filt(rng.standard_normal(n), "lowpass", 90)))
    buzz = norm(filt(saw, "bandpass", [280, 5000])) * sputter * decay(n, 0.13, 0.002)
    d = place(d, sparks, 0.0, 0.55)
    d = place(d, buzz, 0.0, 0.3)
    d = soft_clip(norm(d), 1.6)
    return outdoors(rng, d, tail=0.6, mix=0.024, cutoff=1400, gap=0.06)


# name: (builder, dBFS RMS of the first 150 ms of the file it replaced, where
# it goes under assets/weapons). The old levels are what the game's volumes
# (player_gun.gd SHOT_SOUNDS, tesla_coil.gd ZAP_VOLUME) were matched to.
SOUNDS = {
    "pistol": (pistol, -22.4, "guns/pistol.wav"),
    "smg": (smg, -13.1, "guns/smg.wav"),
    "revolver": (revolver, -23.7, "guns/revolver.wav"),
    "shotgun": (shotgun, -17.0, "guns/shotgun.wav"),
    "assault_rifle": (assault_rifle, -21.5, "guns/assault_rifle.wav"),
    "sniper": (sniper, -15.8, "guns/sniper.wav"),
    "minigun": (minigun, -24.9, "guns/minigun.wav"),
    "rivet_gun": (rivet_gun, -23.9, "guns/rivet_gun.wav"),
    "tesla": (tesla, -19.7, "equipment/tesla.wav"),
}


def write_wav(path, st, rng):
    # TPDF dither down to 16-bit.
    d = (rng.random(st.shape) - rng.random(st.shape)) / 32768.0
    pcm = np.clip(np.round((st + d) * 32767.0), -32768, 32767).astype(np.int16)
    wavfile.write(path, SR, pcm)


def main(argv):
    install = "--install" in argv
    names = [a for a in argv if not a.startswith("--")] or list(SOUNDS)
    OUT.mkdir(exist_ok=True)
    for seed, (name, (build, rms150, where)) in enumerate(SOUNDS.items()):
        if name not in names:
            continue
        rng = np.random.default_rng(1000 + seed)
        st, boost = finish(build(rng), rms150)
        path = OUT / f"{name}.wav"
        write_wav(path, st, rng)
        note = f"  (have the game play it {boost:.2f}x louder)" if boost > 1.0 else ""
        print(f"{name:14s} {len(st) / SR:.2f} s  peak {20 * np.log10(np.max(np.abs(st))):.1f} dBFS  -> {path}{note}")
        if install:
            shutil.copyfile(path, ASSETS / where)
            print(f"{'':14s} installed over {ASSETS / where}")


if __name__ == "__main__":
    main(sys.argv[1:])
