#!/usr/bin/env python3
"""Makes the soft sounds of the room from scratch (no recordings, no downloads).

Usage:  python3 scripts/generate_sounds.py
Needs:  pip install numpy
Output: Sources/CozyQuickNoteDesk/Resources/sound_pin.wav      a pin pressed into cork
        Sources/CozyQuickNoteDesk/Resources/sound_tick.wav     two quick strokes of a pencil
        Sources/CozyQuickNoteDesk/Resources/sound_rustle.wav   a sheet of paper
"""
import wave
from pathlib import Path

import numpy as np

RATE = 44100
RES = Path(__file__).resolve().parent.parent / "Sources/CozyQuickNoteDesk/Resources"
rng = np.random.RandomState(12)


def seconds(length):
    return np.arange(int(RATE * length)) / RATE


def noise(length, low, high):
    """Noise between two pitches (Hz), with soft edges so that nothing whistles."""
    n = int(RATE * length)
    pitch = np.fft.rfftfreq(n, 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(pitch, 1)) ** 4) / (1 + (pitch / high) ** 4)
    sound = np.fft.irfft(np.fft.rfft(rng.normal(0, 1, n)) * shape, n)
    return sound / np.abs(sound).max()


def swell(t, start, rise, fall):
    """Quiet, then quickly up after `start` and slowly down again."""
    s = np.maximum(t - start, 0)
    return (1 - np.exp(-s / rise)) * np.exp(-s / fall)


def save(name, sound, peak):
    """`peak` (0...1) is the loudest moment. All sounds stay well below full volume."""
    edge = int(RATE * 0.004)
    sound[:edge] *= np.linspace(0, 1, edge)
    tail = int(RATE * 0.03)
    sound[-tail:] *= np.linspace(1, 0, tail) ** 2
    sound = sound / np.abs(sound).max() * peak
    with wave.open(str(RES / f"sound_{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())
    print(f"sound_{name}.wav  {len(sound) / RATE:.2f} s  peak {peak}")


# A pin: a short low "tup" in the cork, with a trace of paper.
t = seconds(0.22)
body = np.sin(2 * np.pi * (150 * t - 160 * t ** 2)) * swell(t, 0.004, 0.0015, 0.030)
paper = noise(0.22, 900, 3200) * swell(t, 0.002, 0.001, 0.012)
save("pin", body + 0.28 * paper, 0.42)

# A tick: a short stroke down and a longer one up, like a pencil on rough paper.
t = seconds(0.34)
grain = 0.65 + 0.35 * noise(0.34, 25, 110)
strokes = 0.7 * swell(t, 0.005, 0.012, 0.022) + swell(t, 0.095, 0.030, 0.055)
save("tick", noise(0.34, 1500, 4800) * strokes * grain, 0.26)

# A rustle: one soft wave of air with small crackles in it.
t = seconds(0.62)
wave_of_air = noise(0.62, 700, 3600) * (0.55 * swell(t, 0.01, 0.07, 0.12) + 0.45 * swell(t, 0.20, 0.06, 0.11))
crackles = np.zeros_like(t)
for start in np.sort(rng.uniform(0.02, 0.45, 26)):
    crackles += noise(0.62, 1600, 5200) * swell(t, start, 0.0008, rng.uniform(0.002, 0.007)) * rng.uniform(0.15, 0.6)
save("rustle", wave_of_air + 0.5 * crackles, 0.30)
