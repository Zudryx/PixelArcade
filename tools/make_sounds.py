#!/usr/bin/env python3
# Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
# SPDX-License-Identifier: GPL-3.0-or-later
"""Synthesizes Pixel Arcade's chiptune sound effects (square waves and noise,
like the NES sound chip) and writes them as .ogg files for the addon."""
import os, subprocess, tempfile, wave
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "PixelArcade", "Sounds")
RATE = 22050

def square(freqs, duty=0.5):
    """A square wave whose pitch follows freqs, one value per sample."""
    phase = np.cumsum(freqs / RATE) % 1.0
    return np.where(phase < duty, 1.0, -1.0)

def env(n, attack=0.002, decay=1.0):
    t = np.arange(n) / RATE
    a = np.clip(t / attack, 0, 1)
    return a * np.exp(-t * decay * 6 / max(t[-1], 1e-3))

def sweep(f0, f1, dur, duty=0.5, decay=1.0):
    n = int(RATE * dur)
    f = np.geomspace(f0, f1, n)
    return square(f, duty) * env(n, decay=decay)

def noise(dur, period=1, decay=1.0, seed=1):
    n = int(RATE * dur)
    rnd = np.random.default_rng(seed)
    raw = rnd.choice([-1.0, 1.0], size=n // period + 1)
    return np.repeat(raw, period)[:n] * env(n, decay=decay)

def notes(seq, dur, duty=0.25):
    parts = []
    for f in seq:
        n = int(RATE * dur)
        parts.append(square(np.full(n, f), duty) * env(n, decay=0.6) if f else np.zeros(n))
    return np.concatenate(parts)

SOUNDS = {
    "drift_shoot": sweep(1400, 400, 0.10, duty=0.25),
    "drift_thrust": noise(0.10, period=6, decay=0.3) * 0.5,
    "drift_boomL": noise(0.55, period=12, decay=0.8),
    "drift_boomS": noise(0.25, period=5, decay=0.9),
    "drift_imp": sweep(500, 900, 0.18, duty=0.125) * 0.6,
    "die": np.concatenate([noise(0.4, period=10, decay=0.7), sweep(600, 80, 0.5, decay=0.5)]),
    "extra": notes([784, 988, 1175, 1568, 0, 1568], 0.07),
    "start": notes([392, 523, 659, 784, 659, 784], 0.09),
    "over": notes([523, 466, 440, 392, 0, 262], 0.16, duty=0.5),
    "select": sweep(800, 1200, 0.05, duty=0.25) * 0.6,
    "out_shoot": np.concatenate([noise(0.03, period=2, decay=0.9) * 0.6, sweep(900, 300, 0.06, duty=0.125) * 0.5]),
    "out_hit": noise(0.18, period=4, decay=0.9) * 0.8,
    "out_bomb": noise(0.6, period=14, decay=0.7),
    "powerup": notes([523, 659, 784, 1047], 0.06),
}

os.makedirs(OUT, exist_ok=True)
for name, wavedata in SOUNDS.items():
    pcm = (np.clip(wavedata, -1, 1) * 0.35 * 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        path = tmp.name
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "4",
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.unlink(path)
print(len(SOUNDS), "sounds written")
