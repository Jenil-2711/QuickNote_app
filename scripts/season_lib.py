"""What a season changes in the room: the leaves of the ivy, and the two small plants.

generate_assets.py uses this only when the environment variable SEASON is set (see generate_seasons.py).
The ivy keeps every leaf in its place; only colours, blossoms, berries, snow and drops are added.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import studio_lib as studio

SEASON = os.environ.get("SEASON")
studio.PALETTE.update({
    "red": ((112, 34, 26), (206, 74, 44)), "rust": ((130, 60, 24), (226, 120, 46)), "gold": ((150, 98, 26), (240, 184, 76)),
    "olive": ((78, 82, 34), (150, 148, 70)), "young": ((62, 120, 44), (158, 206, 96)), "cold": ((28, 62, 52), (84, 124, 106)),
    "pale": ((46, 80, 66), (112, 146, 126)), "wet": ((18, 66, 40), (66, 148, 78))})
# Its own random numbers, so that everything else in the room stays as it is.
own = random.Random(77)
Q = 4                                              # small things are drawn four times as large


def tone(usual):
    r = own.random()
    if SEASON == "autumn":
        return "red" if r < 0.24 else "rust" if r < 0.56 else "gold" if r < 0.84 else "olive"
    if SEASON == "spring":
        return "young" if r < 0.55 else usual
    if SEASON == "winter":
        return "cold" if r < 0.7 else "pale"
    if SEASON == "monsoon":
        return "wet" if r < 0.6 else usual
    return usual


def lay(canvas, image, x, y, blur, strength, dx=2, dy=3):
    """An image with its soft shadow."""
    shadow, pad = studio.shadow_of(image, blur, strength)
    studio._alpha(canvas, shadow, int(x + dx - pad), int(y + dy - pad))
    studio._alpha(canvas, image, int(x), int(y))


def blossom(canvas, x, y, size):
    colour = own.choice([(250, 202, 216), (252, 226, 232), (244, 178, 202)])
    w = int(size * 2.6)
    image = Image.new("RGBA", (w * Q, w * Q))
    d, c, start = ImageDraw.Draw(image), w * Q / 2, own.uniform(0, 6)
    for k in range(5):
        a, r = start + 2 * math.pi * k / 5, size * 0.46 * Q
        px, py = c + math.cos(a) * size * 0.55 * Q, c + math.sin(a) * size * 0.55 * Q
        d.ellipse((px - r, py - r, px + r, py + r), fill=tuple(min(255, int(v * own.uniform(0.95, 1.03))) for v in colour) + (255,),
                  outline=tuple(int(v * 0.84) for v in colour) + (255,), width=Q // 2)
    r = size * 0.24 * Q
    d.ellipse((c - r, c - r, c + r, c + r), fill=(250, 214, 110, 255))
    lay(canvas, image.resize((w, w), Image.LANCZOS), x - w / 2, y - w / 2, 3, 0.35)


def berries(canvas, x, y, size):
    d = ImageDraw.Draw(canvas)
    for dx, dy in ((0, 0), (size * 1.3, size * 0.4), (size * 0.5, size * 1.3)):
        left, top, r = x + dx - size * 0.75, y + dy - size * 0.75, size * 1.5
        d.ellipse((left, top, left + r, top + r), fill=(186, 38, 40, 255), outline=(120, 20, 24, 255))
        d.ellipse((left + size * 0.35, top + size * 0.3, left + size * 0.7, top + size * 0.65), fill=(250, 190, 190, 255))


def drop(canvas, x, y, size):
    """A drop of rain hanging on a leaf."""
    w = int(size * 3)
    image = Image.new("RGBA", (w * Q, w * Q))
    d, c, r = ImageDraw.Draw(image), w * Q / 2, size * Q
    d.polygon([(c, c - r * 1.35), (c + r * 0.62, c), (c - r * 0.62, c)], fill=(196, 226, 232, 190))
    d.ellipse((c - r * 0.75, c - r * 0.45, c + r * 0.75, c + r * 0.95), fill=(196, 226, 232, 190), outline=(90, 140, 130, 120), width=2)
    d.ellipse((c - r * 0.42, c - r * 0.20, c - r * 0.06, c + r * 0.18), fill=(255, 255, 255, 245))
    studio._alpha(canvas, image.resize((w, w), Image.LANCZOS), int(x - w / 2), int(y - w / 2))


def snowy(leaf, side):
    """A thin line of snow on the side of the leaf that lies on top."""
    a = np.asarray(leaf, float).copy()
    h, w = a.shape[:2]
    y = np.mgrid[0:h, 0:w][0]
    body = a[..., 3] > 40
    first = np.where(body.any(0), body.argmax(0), h) if side > 0 else np.where(body.any(0), h - 1 - body[::-1].argmax(0), -h)
    depth = (y - first[None]) if side > 0 else (first[None] - y)
    rough = studio.noise(w, h, 4, 4, own.randint(0, 9999))
    amount = np.clip(1.15 - depth / (h * (0.05 + 0.13 * rough)), 0, 1) * (depth >= 0) * 0.92
    a[..., :3] = a[..., :3] * (1 - amount[..., None]) + np.array((240, 246, 252)) * amount[..., None]
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def ivy_strand(canvas, x, y0, length, rnd, size=46, sway=22):
    """The same strand as studio_lib.ivy_strand, leaf by leaf, in the clothes of the season."""
    points = [(x + math.sin(i / 55 + x) * sway * (i / length + 0.2), y0 + i) for i in range(0, int(length), 8)]
    studio.stem(ImageDraw.Draw(canvas), points, 3)
    i, side, extra = 14, 1, []
    while i < length:
        px, py = points[min(len(points) - 1, int(i / 8))]
        s = size * (0.75 + 0.5 * rnd.random()) * (1.0 - 0.25 * i / length)
        leaf = studio.leaf("ivy", int(s), tone(rnd.choice(["deep", "mid", "mid", "fresh"])), seed=rnd.randint(0, 99999))
        angle = 90 + side * (40 + rnd.random() * 35) + rnd.uniform(-10, 10)
        studio.paste_leaf(canvas, snowy(leaf, side) if SEASON == "winter" else leaf, (px, py), angle)
        chance = {"spring": 0.30, "winter": 0.10, "monsoon": 0.34}.get(SEASON, 0)
        if py > 20 and own.random() < chance:
            extra.append((px + side * own.uniform(8, 30), py + own.uniform(6, 26)))
        side *= -1
        i += rnd.uniform(15, 26)
    for ex, ey in extra:
        if SEASON == "spring":
            blossom(canvas, ex, ey, own.uniform(10, 15))
        elif SEASON == "winter":
            berries(canvas, ex, ey, own.uniform(5, 7))
        else:
            drop(canvas, ex, ey, own.uniform(4.5, 7))


# ------------------------------------------------------------ the small plants
NEEDS_POT = SEASON != "autumn"                     # a pumpkin stands on the books by itself


def small_plant(canvas, x, y, size):
    """Its foot is at (x, y); `size` is about half its height."""
    w = int(size * 4.4)
    image = Image.new("RGBA", (w * Q, w * Q))
    d = ImageDraw.Draw(image)
    {"spring": tulips, "summer": sunflowers, "monsoon": fern, "autumn": pumpkins, "winter": fir}[SEASON](d, w * Q / 2, (w - 4) * Q, size * Q)
    lay(canvas, image.resize((w, w), Image.LANCZOS), x - w / 2, y - w + 1, 5, 0.38, 4, 5)


def shaded(colour, light):
    return tuple(min(255, int(v * light)) for v in colour) + (255,)


def tulips(d, c, b, z):
    for dx, h, colour in ((-0.62, 1.5, (232, 96, 116)), (0.58, 1.55, (250, 196, 84)), (-0.2, 2.05, (246, 150, 168)), (0.24, 1.85, (222, 84, 104))):
        x, y, r = c + dx * z, b - h * z, 0.30 * z
        d.line([(c + dx * z * 0.2, b), (c + dx * z * 0.7, b - h * z * 0.5), (x, y)], fill=(86, 132, 66, 255), width=int(0.09 * z))
        d.polygon([(c + dx * z * 0.2, b), (c + dx * z * 1.5 - 0.1 * z, b - h * z * 0.72), (c + dx * z * 0.75, b - h * z * 0.35)], fill=(98, 148, 74, 255))
        for side, light in ((-0.55, 0.86), (0.55, 0.92), (0, 1.06)):
            m = x + side * r
            d.polygon([(m - r * 0.62, y + r * 0.5), (m - r * 0.5, y - r * 0.5), (x + side * r * 1.2, y - r * 1.35), (m + r * 0.5, y - r * 0.5),
                       (m + r * 0.62, y + r * 0.5), (x, y + r * 0.95)], fill=shaded(colour, light))


def sunflowers(d, c, b, z):
    for dx, h, r in ((-0.62, 1.35, 0.40), (0.66, 1.5, 0.40), (0, 2.0, 0.48)):
        x, y, big = c + dx * z, b - h * z, r * z
        d.line([(c + dx * z * 0.2, b), (x, y)], fill=(84, 126, 60, 255), width=int(0.10 * z))
        d.ellipse((c + dx * z * 0.9 - 0.3 * z, b - h * z * 0.5, c + dx * z * 0.9 + 0.22 * z, b - h * z * 0.32), fill=(96, 146, 70, 255))
        for ring, colour in ((1.0, (236, 164, 40, 255)), (0.82, (250, 196, 62, 255))):
            for k in range(14):
                a, wide = 2 * math.pi * k / 14 + (0 if ring == 1 else 0.22), big * 0.24
                qx, qy = x + math.cos(a) * big * 0.62 * ring, y + math.sin(a) * big * 0.62 * ring
                d.polygon([(qx - math.sin(a) * wide, qy + math.cos(a) * wide), (x + math.cos(a) * big * 1.12 * ring, y + math.sin(a) * big * 1.12 * ring),
                           (qx + math.sin(a) * wide, qy - math.cos(a) * wide), (x, y)], fill=colour)
        for share, colour in ((0.42, (96, 58, 32, 255)), (0.24, (124, 80, 44, 255))):
            d.ellipse((x - big * share, y - big * share, x + big * share, y + big * share), fill=colour)


def fern(d, c, b, z):
    """Long arching leaves, fresh from the rain."""
    for lean, h, light in ((-1.25, 1.05, 0.80), (1.25, 1.1, 0.82), (-0.85, 1.55, 0.92), (0.9, 1.6, 0.94), (-0.35, 1.95, 1.04), (0.38, 1.9, 1.08), (0.02, 2.1, 1.14)):
        line = [(c + lean * z * t ** 1.6, b - h * z * (1 - (1 - t) ** 1.7) + abs(lean) * z * 0.42 * t ** 3) for t in np.linspace(0, 1, 15)]
        d.line(line, fill=shaded((52, 112, 58), light), width=max(1, int(0.05 * z)), joint="curve")
        for k in range(2, 15):
            (x0, y0), (x1, y1) = line[k - 1], line[k]
            along, wide = math.atan2(y1 - y0, x1 - x0), 0.34 * z * math.sin(math.pi * min(1, (k + 1) / 15.5)) + 0.04 * z
            for side in (-1, 1):
                a = along + side * 1.05
                tip = (x1 + math.cos(a) * wide, y1 + math.sin(a) * wide)
                d.polygon([(x1 - math.cos(along) * 0.06 * z, y1 - math.sin(along) * 0.06 * z), tip, (x1 + math.cos(along) * 0.06 * z, y1 + math.sin(along) * 0.06 * z)],
                          fill=shaded((74, 158, 78), light))
    for dx, h in ((-0.75, 1.15), (0.72, 1.3), (0.15, 1.75)):
        x, y, r = c + dx * z, b - h * z, 0.075 * z
        d.ellipse((x - r, y - r, x + r, y + r * 1.3), fill=(204, 232, 236, 230))


def pumpkins(d, c, b, z):
    for x, size, colour in ((c + 0.80 * z, 0.56 * z, (226, 190, 128)), (c - 0.25 * z, 0.92 * z, (228, 126, 44))):
        for side, wide, light in ((-0.62, 0.5, 0.74), (0.62, 0.5, 0.78), (-0.34, 0.52, 0.92), (0.34, 0.52, 0.94), (0, 0.46, 1.08)):
            d.ellipse((x + (side - wide) * size, b - 1.42 * size, x + (side + wide) * size, b), fill=shaded(colour, light), outline=shaded(colour, 0.62), width=Q // 2)
        d.polygon([(x - 0.1 * size, b - 1.36 * size), (x - 0.02 * size, b - 1.84 * size), (x + 0.2 * size, b - 1.86 * size), (x + 0.12 * size, b - 1.36 * size)],
                  fill=(108, 110, 58, 255))


def fir(d, c, b, z):
    d.rectangle((c - 0.10 * z, b - 0.5 * z, c + 0.10 * z, b), fill=(104, 70, 44, 255))
    for k, (wide, low, h) in enumerate(((1.0, 0.30, 0.95), (0.80, 0.82, 0.90), (0.56, 1.34, 0.92))):
        top, bottom = b - (low + h) * z, b - low * z
        right = [(c + wide * z * t / 6 + (0 if t % 2 else 0.07 * z), top + (bottom - top) * t / 6) for t in range(1, 7)]
        under = [(c + wide * z * (1 - 2 * t / 7), bottom + (0.10 * z if t % 2 else 0)) for t in range(8)]
        d.polygon([(c, top)] + right + under + [(2 * c - x, y) for x, y in right[::-1]], fill=(38 + 8 * k, 86 + 9 * k, 64 + 5 * k, 255))
        for side in (-1, 1):
            d.line([(c + side * wide * z * 0.16, top + (bottom - top) * 0.24), (c + side * wide * z * 0.92, bottom - 0.03 * z)], fill=(236, 243, 250, 255), width=int(0.08 * z))
    for dx, h in ((-0.5, 0.62), (0.42, 0.58), (-0.2, 1.12), (0.32, 1.2), (-0.08, 0.8), (0.06, 1.72)):
        r = 0.085 * z
        d.ellipse((c + dx * z - r, b - h * z - r, c + dx * z + r, b - h * z + r), fill=(250, 214, 130, 255))
    d.polygon([(c + math.sin(math.pi * k / 5) * z * (0.09 if k % 2 else 0.20), b - 2.30 * z - math.cos(math.pi * k / 5) * z * (0.09 if k % 2 else 0.20)) for k in range(10)],
              fill=(250, 208, 96, 255))
