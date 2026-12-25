#!/usr/bin/env python3
"""Makes the soft sounds of the room from scratch (no recordings, no downloads).

Usage:  python3 scripts/generate_sounds.py
Needs:  pip install numpy
Output: Sources/CozyQuickNoteDesk/Resources/sound_pin.wav      a pin pressed into cork
        Sources/CozyQuickNoteDesk/Resources/sound_tick.wav     two quick strokes of a pencil
        Sources/CozyQuickNoteDesk/Resources/sound_rustle.wav   a sheet of paper
        Sources/CozyQuickNoteDesk/Resources/sound_chime.wav    the focus timer is done
        Sources/CozyQuickNoteDesk/Resources/sound_bell.wav, sound_meow.wav   the kitten and the bell for it
        Sources/CozyQuickNoteDesk/Resources/ambient_<name>.wav rain, window, fireplace, forest, sea, night: 24 seconds
                                                               each, made in a circle so that they loop without a gap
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


# The focus timer: two low, warm notes that swell and fade, like a small wooden chime in another room.
t = seconds(2.6)
chime = np.zeros_like(t)
for start, tone, loud in ((0.0, 293.66, 1.0), (0.42, 440.0, 0.8)):
    for part, share, fall in ((1, 1.0, 0.62), (2, 0.16, 0.30), (3.01, 0.05, 0.14)):
        chime += loud * share * np.sin(2 * np.pi * tone * part * np.maximum(t - start, 0)) * swell(t, start, 0.022, fall)
save("chime", chime, 0.20)


# The bell under the kitten's house: small, and soft like brass wrapped in cloth.
t = seconds(1.5)
ring = np.zeros_like(t)
for part, share, fall in ((1, 1.0, 0.42), (2.02, 0.35, 0.24), (2.98, 0.18, 0.15), (4.16, 0.08, 0.08)):
    ring += share * np.sin(2 * np.pi * 1046.5 * part * t) * swell(t, 0.0, 0.004, fall)
save("bell", ring, 0.13)

# The kitten: small and high, opening from "m" to "e" and closing to "w".
t = seconds(0.62)
u = t / 0.62
pitch = np.interp(u, [0, 0.18, 0.45, 1], [640, 800, 860, 590]) * (1 + 0.006 * np.sin(2 * np.pi * 6.5 * t))
turn = 2 * np.pi * np.cumsum(pitch) / RATE
low, high = np.interp(u, [0, 0.2, 0.5, 1], [500, 1050, 1150, 620]), np.interp(u, [0, 0.22, 0.5, 1], [1500, 2700, 2350, 1200])
voice = np.zeros_like(t)
for k in range(1, 14):
    tone = k * pitch
    mouth = 1 / (1 + ((tone - low) / 260) ** 2) + 0.62 / (1 + ((tone - high) / 380) ** 2) + 0.10 / (1 + ((tone - 4200) / 700) ** 2)
    voice += mouth / k ** 0.55 * np.sin(k * turn + k * 0.7)
voice *= np.clip(u / 0.16, 0, 1) ** 1.4 * np.clip((1 - u) / 0.55, 0, 1) ** 1.3
save("meow", voice, 0.20)


# ------------------------------------------------------------ ambient sounds
# Nothing here is quicker than 12 kHz, so half the usual rate is enough and keeps the files small.
SLOW_RATE, LENGTH = 24000, 24
COUNT = SLOW_RATE * LENGTH
PITCH = np.fft.rfftfreq(COUNT, 1 / SLOW_RATE)
CLOCK = np.arange(COUNT) / SLOW_RATE


def between(low, high):
    return lambda pitch: 1 / (1 + (low / pitch) ** 2) / (1 + (pitch / high) ** 2)


def circle(seed, shape):
    """Noise whose end joins its beginning."""
    sound = np.fft.irfft(np.fft.rfft(np.random.RandomState(seed).normal(0, 1, COUNT)) * shape(np.maximum(PITCH, 1)), COUNT)
    return sound / sound.std()


def drift(seed, quickest):
    """A slow, random coming and going between 0 and 1."""
    sound = np.fft.irfft(np.fft.rfft(np.random.RandomState(seed).normal(0, 1, COUNT)) * (PITCH > 0.03) / (1 + (PITCH / quickest) ** 6), COUNT)
    return (sound - sound.min()) / (sound.max() - sound.min())


def add(sound, start, piece):
    np.add.at(sound, (start + np.arange(len(piece))) % COUNT, piece)


def short(length):
    return np.arange(int(SLOW_RATE * length)) / SLOW_RATE


def rain(r):
    sound = 0.55 * circle(2, between(500, 7500)) * (0.85 + 0.15 * drift(3, 0.3)) + 0.25 * circle(4, between(120, 500))
    for _ in range(94 * LENGTH):
        t = short(0.03)
        add(sound, r.randint(COUNT), r.uniform(0.2, 1.5) ** 2 * np.sin(2 * np.pi * r.uniform(1400, 5200) * t) * np.exp(-t / r.uniform(0.002, 0.006)))
    return sound


def window(r):
    sound = 0.30 * circle(12, between(250, 2600)) + 0.30 * circle(13, between(60, 260))
    for _ in range(26 * LENGTH):                                             # drops on the glass
        t, tone = short(0.07), r.uniform(500, 1500)
        add(sound, r.randint(COUNT), r.uniform(0.3, 1.7) ** 2 * np.sin(2 * np.pi * tone * (t + 1.2 * t ** 2)) * np.exp(-t / r.uniform(0.005, 0.014)))
    return sound


def fireplace(r):
    sound = 0.50 * circle(22, between(35, 240)) * (0.6 + 0.4 * drift(23, 0.8)) + 0.10 * circle(24, between(400, 2500)) * (0.4 + 0.6 * drift(25, 1.2))
    for _ in range(21 * LENGTH):                                             # crackles
        n = int(SLOW_RATE * r.uniform(0.003, 0.02))
        add(sound, r.randint(COUNT), r.exponential(1.1) * r.normal(0, 1, n) * np.exp(-np.arange(n) / (n / 5)))
    for _ in range(LENGTH):                                                  # and now and then a pop
        t = short(0.09)
        add(sound, r.randint(COUNT), 2.6 * (0.6 * r.normal(0, 1, len(t)) + np.sin(2 * np.pi * r.uniform(180, 420) * t)) * np.exp(-t / 0.012))
    return sound


def forest(r):
    sound = 0.55 * circle(33, between(300, 3800)) * (0.15 + 0.85 * drift(32, 0.25) ** 1.6) + 0.12 * circle(34, between(90, 300))
    for _ in range(LENGTH):                                                  # birds, a few notes each
        start, tone = r.randint(COUNT), r.uniform(2300, 4200)
        for note in range(r.randint(2, 6)):
            length = r.uniform(0.05, 0.13)
            t, bend = short(length), r.uniform(-9000, 9000)
            song = np.sin(2 * np.pi * (tone * t + bend * t * t / 2 + 30 * np.sin(2 * np.pi * 28 * t) / 28)) * np.sin(np.pi * t / length) ** 2
            add(sound, start + int(note * SLOW_RATE * r.uniform(0.12, 0.2)), r.uniform(0.12, 0.40) * song)
    return sound


def sea(_):
    sound = np.zeros(COUNT)
    for seed, shift in ((41, 0), (42, 0.37), (43, 0.71)):                    # three waves, one every 8 seconds each
        part = (CLOCK / 8 + shift) % 1
        height = np.maximum(np.where(part < 0.35, (part / 0.35) ** 2, np.exp(-(part - 0.35) * 4.2)), 0.06)
        sound += height * (0.7 * circle(seed, between(180, 1500)) + 0.45 * circle(seed + 10, between(1200, 6000)) * height)
    return 0.7 * sound + 0.15 * circle(49, between(40, 160))


def night(_):
    sound = 0.045 * circle(52, between(150, 900))
    for tone, pace, loud, shift in ((4210, 2.0, 0.16, 0), (4630, 1.75, 0.11, 0.4), (3890, 2.25, 0.07, 0.7)):        # crickets
        part = (CLOCK * pace + shift) % 1
        chirp = np.where(part < 0.42, np.abs(np.sin(np.pi * part / 0.42)) ** 0.5, 0) * (0.5 + 0.5 * np.sin(2 * np.pi * 32 * CLOCK)) ** 2
        sound += loud * np.sin(2 * np.pi * tone * CLOCK) * chirp * (0.55 + 0.45 * drift(tone, 0.15))
    return sound


for number, make in enumerate((rain, window, fireplace, forest, sea, night)):
    sound = make(np.random.RandomState(number * 10 + 1))
    sound -= sound.mean()
    sound = np.tanh(sound / sound.std() * 0.34) * 0.32                       # all equally loud, without hard peaks
    with wave.open(str(RES / f"ambient_{make.__name__}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(SLOW_RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())
    seam = abs(sound[0] - sound[-1]) / np.abs(np.diff(sound)).max()
    print(f"ambient_{make.__name__}.wav  {LENGTH} s  loudness {sound.std():.3f}  seam {seam:.2f}")
