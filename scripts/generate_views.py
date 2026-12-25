#!/usr/bin/env python3
"""Draws what can be seen through the window of the room, from scratch (no photos, no downloads).

Usage:  python3 scripts/generate_views.py
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/view_<name>_<light>.jpg   sea, mountains, hills, hillsSnow and city,
                                                                      each by day, at sunset and at night
        Sources/CozyQuickNoteDesk/Resources/wall_<name>.jpg           other walls: wood, brick and hexagons, evenly lit
        Sources/CozyQuickNoteDesk/Resources/wall_hexagonGlow.jpg      how much of the light behind the hexagons is seen
        Sources/CozyQuickNoteDesk/Resources/weather_clouds.png        drifting clouds; left and right edge match

The board rests in front of the middle, so what matters stands above y = 500 or at the sides.
"""
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio_lib import wood  # noqa: E402

RES = Path(__file__).resolve().parent.parent / "Sources/CozyQuickNoteDesk/Resources"
W, H = 2400, 1165                 # the wall above the desk in room.jpg
SAVED = (2000, 971)
LIGHTS = ("day", "sunset", "night")
SKY = {"day": [(0, (92, 146, 198)), (0.7, (196, 218, 228))],
       "sunset": [(0, (92, 82, 124)), (0.25, (196, 112, 104)), (0.5, (236, 156, 92)), (0.75, (244, 196, 128))],
       "night": [(0, (12, 16, 32)), (0.7, (34, 36, 56))]}
CLOUD = {"day": (244, 246, 248), "sunset": (252, 160, 116), "night": (46, 48, 66)}


# ------------------------------------------------------------ tools
def rng(seed):
    return np.random.RandomState(seed)


def to_image(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))


def gradient(stops):
    y = np.linspace(0, 1, H)
    line = np.stack([np.interp(y, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    return np.repeat(line[:, None], W, 1)


def smooth(shape, fx, fy, seed, wrap=False):
    """Soft random hills between 0 and 1; `fx` and `fy` are how many fit across and down."""
    fx = int(fx) if wrap else fx
    g = rng(seed).rand(int(fy) + 3, int(fx) + 3)
    if wrap:
        g[:, fx] = g[:, 0]
    y, x = np.linspace(0, fy, shape[0]), np.linspace(0, fx, shape[1], endpoint=not wrap)
    yi, xi = y.astype(int), x.astype(int)
    ty, tx = y - yi, x - xi
    ty, tx = ty ** 3 * (ty * (ty * 6 - 15) + 10), tx ** 3 * (tx * (tx * 6 - 15) + 10)
    top = g[np.ix_(yi, xi)] * (1 - tx) + g[np.ix_(yi, xi + 1)] * tx
    bottom = g[np.ix_(yi + 1, xi)] * (1 - tx) + g[np.ix_(yi + 1, xi + 1)] * tx
    return top * (1 - ty[:, None]) + bottom * ty[:, None]


def billows(shape, fx, fy, seed, octaves=6, wrap=False):
    a = sum(smooth(shape, fx * 2 ** k, fy * 2 ** k, seed + k, wrap) * 0.5 ** k for k in range(octaves))
    return (a - a.min()) / (a.max() - a.min())


def ridges(shape, fx, fy, seed, octaves, gain):
    total, weight, size = np.zeros(shape), np.ones(shape), 1.0
    for k in range(octaves):
        n = (1 - np.abs(2 * smooth(shape, fx * 2 ** k, fy * 2 ** k, seed + k) - 1)) ** 2
        total += size * n * weight
        weight = np.clip(n * 1.6, 0, 1)
        size *= gain
    return (total - total.min()) / (total.max() - total.min())


def sky(light, seed, low=0.5):
    cover = np.clip((billows((H, W), 5, 7, seed) - low) * 3, 0, 1)[..., None] * (0.2 if light == "night" else 0.6)
    return gradient(SKY[light]) * (1 - cover) + np.array(CLOUD[light], float) * cover


def stars(image, seed, lowest):
    r, d = rng(seed), ImageDraw.Draw(image, "RGBA")
    for _ in range(170):
        x, y, z = r.uniform(0, W), r.uniform(0, lowest), r.uniform(0.8, 2)
        d.ellipse((x - z, y - z, x + z, y + z), fill=(190, 196, 214, int(r.uniform(50, 150))))


def dim(color, light):
    """A daytime colour in another light."""
    part = {"day": (1, 1, 1), "sunset": (0.92, 0.68, 0.62), "night": (0.17, 0.20, 0.31)}[light]
    return tuple(int(c * p) for c, p in zip(color, part))


# ------------------------------------------------------------ city
def city(light):
    r = rng(4)
    image = to_image(sky(light, 8))
    if light == "night":
        stars(image, 1, 300)
    d = ImageDraw.Draw(image)
    far = np.array({"day": (150, 172, 190), "sunset": (176, 112, 112), "night": (26, 29, 46)}[light], float)
    near = np.array({"day": (70, 86, 104), "sunset": (60, 44, 66), "night": (11, 13, 22)}[light], float)
    lit = {"day": 0.04, "sunset": 0.22, "night": 0.30}[light]
    strength = {"day": 0.5, "sunset": 0.7, "night": 0.46}[light]              # never glaring in a dark room
    for i, (top, vary, narrow, wide, cell) in enumerate(((110, 150, 60, 120, 0), (130, 190, 80, 150, 11), (170, 300, 130, 230, 18))):
        x = -r.randint(60)
        color = far + (near - far) * (i / 2)
        while x < W:
            w = r.randint(narrow, wide)
            roof = top + r.randint(vary) - (60 if i == 1 and r.rand() < 0.25 else 0)
            if i == 2 and 380 < x < 1950:
                roof += 90                                                    # lower where the towers behind should be seen
            wall = tuple(int(v) for v in np.clip(color * r.uniform(0.86, 1.14), 0, 255))
            d.rectangle((x, roof, x + w, H), fill=wall)
            kind = r.rand()
            if kind < 0.25:
                d.rectangle((x + w * 0.2, roof - 26, x + w * 0.8, roof), fill=wall)
            elif kind < 0.4:
                d.line((x + w / 2, roof - 80, x + w / 2, roof), fill=wall, width=5)
            for y in range(roof + 12, H, int(cell * 1.5)) if cell else ():
                busy = r.rand() < 0.12
                for wx in range(x + 8, x + w - cell // 2 - 4, cell):
                    on = r.rand() < (lit * 2 if busy else lit)
                    glow = np.array([(255, 206, 130), (255, 228, 176), (216, 226, 240)][r.choice(3, p=[0.6, 0.3, 0.1])], float)
                    part = strength * r.uniform(0.6, 1)
                    pane = (wx, y, wx + cell * 0.5, y + cell * 0.75)
                    if on:
                        d.rectangle(pane, fill=tuple(int(v) for v in np.array(wall) * (1 - part) + glow * part))
                    elif light != "night":
                        d.rectangle(pane, fill=tuple(int(v * 0.86) for v in wall))
            x += w + (r.randint(0, 50) if i else 0)
    return image


# ------------------------------------------------------------ hills
def hills(light, snow=False):
    r = rng(6)
    image = to_image(sky(light, 3, 0.55))
    if light == "night":
        stars(image, 2, 420)
    d = ImageDraw.Draw(image)
    colors = [(190, 202, 214), (204, 214, 224), (216, 224, 232), (230, 235, 242)] if snow else \
             [(158, 180, 196), (128, 158, 158), (96, 134, 112), (66, 100, 76)]
    for i, (color, base, amp) in enumerate(zip(colors, (0.24, 0.38, 0.52, 0.74), (0.07, 0.05, 0.05, 0.04))):
        def ground(x):
            return H * (base + amp * math.sin(x / W * (9 + 4 * i) + i * 2) + amp * 0.4 * math.sin(x / W * 31 + i))
        d.polygon([(0, H)] + [(x, ground(x)) for x in range(0, W + 9, 8)] + [(W, H)], fill=dim(color, light))
        for _ in range((0, 26, 90, 60)[i]):
            x, size = r.uniform(0, W), r.uniform(50, 100) * (0.5 if i == 1 else 1 + 0.6 * (i - 2))
            foot = ground(x) + 8
            tree = dim(tuple(int(v * 0.66 + r.uniform(-8, 8)) for v in ((104, 134, 126) if snow else color)), light)
            for q in (0, 0.3, 0.55):
                half = size * 0.3 * (1 - q * 0.8)
                d.polygon([(x - half, foot - size * q), (x + half, foot - size * q), (x, foot - size * (q + 0.55))], fill=tree)
                if snow:
                    d.polygon([(x - half * 0.5, foot - size * (q + 0.27)), (x + half * 0.5, foot - size * (q + 0.27)),
                               (x, foot - size * (q + 0.55))], fill=dim((238, 242, 247), light))
    return image


# ------------------------------------------------------------ sea
def sea(light):
    r, horizon = rng(1), int(H * 0.42)
    a = sky(light, 12)
    y = np.linspace(0, 1, H - horizon)[:, None, None]
    near, far = {"day": ((38, 96, 130), (112, 168, 196)), "sunset": ((74, 62, 98), (226, 150, 112)), "night": ((10, 14, 28), (30, 36, 58))}[light]
    a[horizon:] = np.array(far) * (1 - y) + np.array(near) * y
    image = to_image(a)
    if light == "night":
        stars(image, 3, horizon - 60)
    d = ImageDraw.Draw(image, "RGBA")
    sun, shine = 900, {"day": (255, 250, 226), "sunset": (255, 216, 150), "night": (176, 182, 198)}[light]
    if light != "day":
        height = 66 if light == "sunset" else 250
        d.ellipse((sun - 34, horizon - height - 34, sun + 34, horizon - height + 34), fill=shine + (255,))
    for _ in range(2600):                                                     # glints on the water, larger when near
        q = r.rand() ** 1.6
        wy, length = horizon + 3 + q * (H - horizon), 8 + q * 90
        below = light != "day" and r.rand() < 0.4
        wx = r.normal(sun, 30 + q * 160) if below else r.uniform(0, W)
        color = shine if below or light == "day" else tuple(int(v * 0.8) for v in shine)
        alpha = {"day": 70, "sunset": 95, "night": 38}[light] * r.uniform(0.3, 1) * (1.4 if below else 0.6)
        d.line((wx - length / 2, wy, wx + length / 2, wy), fill=color + (int(alpha),), width=int(1 + q * 4))
    land = {"day": (74, 108, 96), "sunset": (70, 50, 72), "night": (12, 16, 26)}[light]
    left = 1440                                                               # a headland with a lighthouse
    d.polygon([(left, horizon + 4)] + [(left + x, horizon + 4 - 70 * max(0, math.sin(x / 760 * math.pi)) ** 1.2 - 8 * math.sin(x / 40))
                                       for x in range(0, 761, 10)] + [(left + 760, horizon + 4)], fill=land + (255,))
    d.rectangle((1792, horizon - 150, 1810, horizon - 60), fill=((236, 232, 224) if light == "day" else land) + (255,))
    d.rectangle((1785, horizon - 166, 1817, horizon - 150), fill=((186, 72, 60) if light == "day" else land) + (255,))
    for x, s in ((690, 1), (1330, 0.7)):                                      # sailing boats
        sail = {"day": (250, 248, 240), "sunset": (140, 119, 82), "night": (34, 38, 54)}[light]
        foot = horizon + 12 * s
        d.polygon([(x - 34 * s, foot), (x + 34 * s, foot), (x + 22 * s, foot + 13 * s), (x - 24 * s, foot + 13 * s)], fill=land + (255,))
        d.polygon([(x, foot - 78 * s), (x, foot - 5), (x + 34 * s, foot - 5)], fill=sail + (255,))
        d.polygon([(x - 5, foot - 66 * s), (x - 5, foot - 5), (x - 28 * s, foot - 5)], fill=sail + (255,))
    return image


# ------------------------------------------------------------ mountains: a landscape with real slopes, snow and light
DEEP, WIDE = 900, 2400
MOUNTAIN_LIGHT = {
    "day": dict(sky=[(0, (116, 156, 198)), (0.45, (190, 212, 226))], cloud=(246, 247, 248), dark=(168, 182, 196), cover=0.75,
                sun=(1.10, 1.02, 0.90), shade=(0.40, 0.48, 0.62), haze=(176, 196, 214), hills=[(84, 104, 116), (56, 74, 78), (36, 50, 48)]),
    "sunset": dict(sky=[(0, (112, 110, 118)), (0.30, (158, 146, 150)), (0.5, (190, 168, 156))], cloud=(226, 178, 166), dark=(92, 92, 102), cover=1,
                   sun=(1.75, 0.86, 0.46), shade=(0.33, 0.36, 0.46), haze=(140, 134, 142), hills=[(44, 58, 68), (26, 36, 44), (13, 18, 22)]),
    "night": dict(sky=[(0, (12, 16, 32)), (0.5, (34, 38, 58))], cloud=(44, 48, 68), dark=(14, 17, 30), cover=0.6,
                  sun=(0.12, 0.14, 0.20), shade=(0.15, 0.18, 0.27), haze=(24, 29, 46), hills=[(14, 20, 32), (9, 13, 22), (5, 8, 14)])}


def heights():
    """The height of the land; rows go from near to far."""
    z, x = np.linspace(0, 1, DEEP)[:, None], np.linspace(0, 1, WIDE)[None]
    peaks = [(0.07, 0.90, 0.12), (0.205, 0.80, 0.17), (0.335, 1.0, 0.13), (0.45, 0.80, 0.10), (0.565, 0.80, 0.15),
             (0.685, 0.97, 0.12), (0.795, 0.78, 0.17), (0.93, 0.95, 0.13)]                      # where, how high, how wide
    outline = np.max([h * np.exp(-np.abs((x - c) / s) ** 1.15) for c, h, s in peaks], 0)
    outline = np.maximum(outline, 0.64)
    rough, fine = ridges((DEEP, WIDE), 6, 3, 5, 8, 0.44), ridges((DEEP, WIDE), 26, 11, 45, 6, 0.52)
    return (outline * (0.66 + 0.52 * rough) + 0.06 * fine * (0.4 + outline)) * np.exp(-((z - 0.72) / 0.26) ** 2)


def mountain_range(look):
    """Colours of the range on the wall, and where it is."""
    h = heights()
    dz, dx = 2.6 / DEEP, 4.2 / WIDE
    gz, gx = np.gradient(h)
    nx, nz = -gx / dx * 0.62, -gz / dz * 0.62
    length = np.sqrt(nx * nx + 1 + nz * nz)
    sun = np.array((1, 0.30, -0.22)) / np.linalg.norm((1, 0.30, -0.22))                         # low, from the right
    direct = np.clip((nx * sun[0] + sun[1] + nz * sun[2]) / length - 0.12, 0, 1) * 1.15
    free = np.ones_like(h)                                                                      # 0 in the shadow of another ridge
    for k in range(4, 360, 8):
        other = np.roll(h, -k, 1)
        other[:, -k:] = 0
        free = np.minimum(free, np.clip(1 - (other - (h + k * dx * 0.30)) * 16, 0, 1))
    n = sum(smooth(h.shape, 60 * 2 ** k, 26 * 2 ** k, 77 + k) * 0.5 ** k for k in range(6)) / 2
    snow = (np.clip((h + 0.16 * (n - 0.5) - 0.30) * 7, 0, 1) * np.clip((1 / length - 0.30 + 0.25 * (n - 0.5)) * 7, 0, 1))[..., None]
    color = np.array((92, 86, 86)) * (0.75 + 0.5 * n[..., None]) * (1 - snow) + np.array((238, 240, 244)) * snow
    color = color * (np.array(look["shade"]) * (0.62 + 0.38 / length[..., None]) + np.array(look["sun"]) * (direct * free)[..., None])
    z = np.linspace(0, 1, DEEP)
    haze = (0.10 + 0.30 * z)[:, None, None] * (1 - np.clip(h, 0, 1)[..., None] * 0.7)
    color = color * (1 - haze) + np.array(look["haze"]) * haze

    crest, foot = 175, 800
    y = foot - (foot - crest) * h / h.max() * (1.10 - 0.10 * z[:, None]) - z[:, None] * 40 + 28.8
    highest = np.minimum.accumulate(y, 0)                                                       # nearer land hides what is behind it
    image, there, rows = np.zeros((H, W, 3)), np.zeros((H, W, 1), bool), np.arange(H)
    for x in range(W):
        first = np.searchsorted(-highest[:, x], -rows, side="left")
        seen = first < DEEP
        image[rows[seen], x] = color[first[seen], x]
        there[rows[seen], x] = True
    return image, there


def ridge_line(seed, base, amp, f):
    x, r, y, size = np.linspace(0, 1, W), rng(seed), np.zeros(W), 1.0
    for k in range(9):
        t = x * f * 2 ** k
        i = t.astype(int)
        u = (t - i) ** 2 * (3 - 2 * (t - i))
        g = r.rand(int(f * 2 ** k) + 4)
        v = g[i] * (1 - u) + g[i + 1] * u
        y += size * ((1 - abs(2 * v - 1)) - 0.5 if k else v - 0.5)
        size *= 0.45
    return base - amp * y


def mountains(light):
    look = MOUNTAIN_LIGHT[light]
    y, u = np.linspace(0, 1, H)[:, None], np.linspace(0, 1, W)[None]
    image = gradient(look["sky"])
    dark = np.clip((billows((H, W), 3, 6, 51, 7) - 0.48) * 3.2, 0, 1)[..., None] * 0.75 * look["cover"]
    image = image * (1 - dark) + np.array(look["dark"]) * dark
    band = np.exp(-((y - (0.10 + 0.18 * u)) / 0.12) ** 2)
    bright = (np.clip((billows((H, W), 4, 5, 31, 7) - 0.36) * 2.6, 0, 1) * (0.35 + 0.65 * band))[..., None] * look["cover"]
    image = image * (1 - bright) + np.array(look["cloud"]) * bright
    if light == "sunset":
        warm = (np.clip(u - 0.55, 0, 1) * (1 - y))[..., None] * 0.9
        image = image * (1 - warm) + np.array((236, 196, 140)) * warm
    land, there = mountain_range(look)
    image = np.where(there, land, image)
    rows = np.arange(H)[:, None]
    for color, base, amp, f, seed in zip(look["hills"], (640, 775, 930), (190, 230, 300), (4, 2.6, 1.7), (3, 8, 14)):
        edge = ridge_line(seed, base, amp, f)[None]
        cover = np.clip((rows - edge) / 2, 0, 1)[..., None]
        down = np.clip((rows - edge) / 240, 0, 1)
        tone = (0.86 + 0.42 * down if base < 900 else 1.15 - 0.4 * down) * (1 + 0.34 * (billows((H, W), 26, 30, seed + 60, 5) - 0.5))
        image = image * (1 - cover) + np.array(color) * tone[..., None] * cover
    return to_image(image + rng(1).normal(0, 1.6, (H, W, 1))).filter(ImageFilter.GaussianBlur(0.7))


# ------------------------------------------------------------ other walls
def wooden_wall():
    image, r, x, i = Image.new("RGB", (W, H)), rng(7), 0, 0
    while x < W:                                                              # upright planks, each a little different
        width, shade = int(r.choice([118, 132, 146])), r.uniform(0.86, 1.12)
        plank = wood(H, width, seed=60 + i, base=tuple(int(c * shade) for c in (84, 58, 42)), ring=17).convert("RGB")
        image.paste(plank.rotate(90, expand=True), (x, 0))
        x, i = x + width, i + 1
        d = ImageDraw.Draw(image)
        d.rectangle((x - 5, 0, x - 1, H), fill=(26, 17, 12))
        d.line((x, 0, x, H), fill=(112, 82, 60), width=2)
    return image


def brick_wall():
    image, r = Image.new("RGB", (W, H), (150, 138, 126)), rng(2)
    d = ImageDraw.Draw(image)
    for row, y in enumerate(range(0, H, 36)):
        for x in range(-(row % 2) * 48, W, 96):
            shade = r.uniform(0.82, 1.12)
            d.rounded_rectangle((x + 2, y + 2, x + 92, y + 32), 3, fill=tuple(int(c * shade) for c in (164, 98, 76)))
    return to_image(np.asarray(image.filter(ImageFilter.GaussianBlur(0.8)), float) + r.normal(0, 5, (H, W, 1)))


def hexagon_wall():
    """The panels, and the light that comes out behind them."""
    size, r = 92, rng(9)
    tall = size * math.sqrt(3) / 2
    panels, mask = Image.new("RGB", (W, H), (74, 70, 84)), Image.new("L", (W, H), 0)
    for column in range(-1, 20):
        for row in range(-1, 9):
            cx, cy = column * size * 1.5, row * 2 * tall + (tall if column % 2 else 0)
            if r.rand() < 0.20 + 0.25 * (cy > 700):
                continue                                                      # here the wall behind is seen
            corners = [(cx + (size - 2) * math.cos(math.pi / 3 * k), cy + (size - 2) * math.sin(math.pi / 3 * k)) for k in range(6)]
            shade = r.randint(62, 104)
            ImageDraw.Draw(panels).polygon(corners, fill=(shade, int(shade * 0.94), int(shade * 1.08)), outline=(40, 38, 48))
            ImageDraw.Draw(mask).polygon(corners, fill=255)
    here = np.asarray(mask, float) / 255
    far, near = (np.asarray(mask.filter(ImageFilter.GaussianBlur(s)), float) / 255 for s in (34, 7))
    glow = np.minimum((far * 0.8 + near * 0.55) * (1 - here), 0.66) + far * 0.10 * here         # no bright lines in the narrow gaps
    return panels, to_image(glow * 255).filter(ImageFilter.GaussianBlur(0.8))


def walls():
    panels, glow = hexagon_wall()
    for name, image in (("wood", wooden_wall()), ("brick", brick_wall()), ("hexagons", panels), ("hexagonGlow", glow)):
        image.resize(SAVED, Image.LANCZOS).save(RES / f"wall_{name}.jpg", quality=88)


# ------------------------------------------------------------ all of them, at the same time
def clouds():
    a = billows((360, 1200), 5, 3, 21, 6, wrap=True)
    down = np.linspace(0, 1, 360)[:, None]
    alpha = np.clip((a - 0.42) * 2.6, 0, 1) * np.clip((1 - down) * 2.2, 0, 1)
    Image.merge("LA", (Image.new("L", (1200, 360), 255), Image.fromarray((alpha * 255).astype(np.uint8)))).save(RES / "weather_clouds.png", optimize=True)


VIEWS = {"sea": sea, "mountains": mountains, "hills": hills, "hillsSnow": lambda light: hills(light, snow=True), "city": city}

if __name__ == "__main__":
    clouds()
    walls()
    jobs = [(name, light) for name in VIEWS for light in LIGHTS]
    failed = 0
    for start in range(0, len(jobs), 4):
        children = []
        for name, light in jobs[start:start + 4]:
            child = os.fork()
            if child == 0:
                VIEWS[name](light).resize(SAVED, Image.LANCZOS).save(RES / f"view_{name}_{light}.jpg", quality=86)
                os._exit(0)
            children.append(child)
        failed += sum(os.waitpid(child, 0)[1] != 0 for child in children)
    sys.exit(f"{failed} views failed" if failed else print(f"{len(jobs)} views and the clouds"))
