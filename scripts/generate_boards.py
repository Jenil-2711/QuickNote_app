#!/usr/bin/env python3
"""Draws the other backgrounds for a board: the frame stays, only the surface inside it changes.

Usage:  python3 scripts/generate_boards.py          (after generate_assets.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/board_{darkCork,felt,chalk,linen,white}.jpg
"""
import math
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent / "Sources/CozyQuickNoteDesk"
RES = ROOT / "Resources"
CORK = Image.open(RES / "board.jpg").convert("RGB")
LAYOUT = (ROOT / "Views/Room/RoomLayout.swift").read_text()


def area(name):
    found = re.search(r"static let " + name + r" = CGRect\(x: ([\d.]+), y: ([\d.]+), width: ([\d.]+), height: ([\d.]+)\)", LAYOUT)
    return [float(v) for v in found.groups()]


frame, inside = area("boardFrame"), area("board")
LEFT = round((inside[0] - frame[0]) / frame[2] * CORK.width)
TOP = round((inside[1] - frame[1]) / frame[3] * CORK.height)
W = round(inside[2] / frame[2] * CORK.width)
H = round(inside[3] / frame[3] * CORK.height)


def clouds(scale, seed):
    """Soft, slow changes, about -0.5 to 0.5."""
    small = np.random.default_rng(seed).random((max(2, H // scale), max(2, W // scale)))
    return np.asarray(Image.fromarray((small * 255).astype("uint8")).resize((W, H), Image.BICUBIC), float) / 255 - 0.5


def grain(blur, seed):
    dots = Image.fromarray((np.random.default_rng(seed).random((H, W)) * 255).astype("uint8"))
    a = np.asarray(dots.filter(ImageFilter.GaussianBlur(blur)), float)
    return (a - a.mean()) / a.std()


def fibres(count, seed, length=9):
    """Short bent hairs, as in felt."""
    r = np.random.default_rng(seed)
    image = Image.new("L", (W, H), 128)
    d = ImageDraw.Draw(image)
    for _ in range(count):
        x, y, a = r.uniform(0, W), r.uniform(0, H), r.uniform(0, 2 * math.pi)
        b, half = a + r.uniform(-0.8, 0.8), length / 2
        middle = (x + math.cos(a) * half, y + math.sin(a) * half)
        d.line([(x, y), middle, (middle[0] + math.cos(b) * half, middle[1] + math.sin(b) * half)], fill=int(r.choice([88, 104, 152, 170])))
    return (np.asarray(image.filter(ImageFilter.GaussianBlur(0.6)), float) - 128) / 128


def tinted(colour, change):
    return np.array(colour, float) * (1 + change[..., None])


def dark_cork():
    return np.asarray(CORK.crop((LEFT, TOP, LEFT + W, TOP + H)), float) * np.array((0.60, 0.52, 0.47))


def felt():
    return tinted((92, 122, 92), clouds(90, 1) * 0.10 + grain(0.8, 1) * 0.018 + fibres(26000, 1) * 0.16)


def chalk():
    """A blackboard that was wiped by hand, in arcs of every size and direction."""
    r = np.random.default_rng(21)
    traces = Image.new("L", (W, H))
    for _ in range(26):
        one = Image.new("L", (W, H))
        x, y, wide, tall = r.uniform(-150, W), r.uniform(-150, H), r.uniform(260, 760), r.uniform(160, 520)
        start = r.uniform(0, 360)
        ImageDraw.Draw(one).arc((x, y, x + wide, y + tall), start, start + r.uniform(35, 120), fill=int(r.uniform(14, 34)), width=int(r.uniform(24, 70)))
        traces = Image.fromarray(np.maximum(np.asarray(traces), np.asarray(one.filter(ImageFilter.GaussianBlur(r.uniform(12, 26))))))
    dust = np.asarray(traces, float) * (0.75 + 0.5 * (clouds(30, 9) + 0.5))
    return tinted((52, 72, 62), clouds(170, 3) * 0.16 + clouds(46, 4) * 0.05 + grain(0.7, 3) * 0.02) + dust[..., None] * 0.55


def linen():
    """Plain weave, four pixels to a thread; each thread is a little lighter or darker for a part of its way."""
    y, x = np.mgrid[0:H, 0:W]
    over = ((x // 4 + y // 4) % 2) * 2 - 1
    edge = (np.minimum(x % 4, 3 - x % 4) + np.minimum(y % 4, 3 - y % 4)) / 2 - 0.5
    r = np.random.default_rng(2)

    def threads(down, across):
        a = r.normal(0, 1, (down, across))
        return np.asarray(Image.fromarray(a.astype("float32")).resize((W, H), Image.BILINEAR), float)

    warp, weft = threads(9, W // 4), threads(H // 4, 14)
    return tinted((214, 198, 170), over * 0.024 + edge * 0.045 + (warp + weft) * 0.011 + clouds(150, 6) * 0.05 + grain(0.6, 6) * 0.010)


def white():
    return tinted((236, 232, 222), clouds(110, 7) * 0.035 + grain(0.6, 7) * 0.012 + fibres(9000, 7, 6) * 0.035)


def in_frame(surface):
    """Into the wooden frame, with the shadow of the frame along the edges."""
    y, x = np.mgrid[0:H, 0:W]
    nearest = np.minimum(np.minimum(x, W - x), np.minimum(y, H - y))
    shade = np.clip(1 - y / 34, 0, 1) * 0.34 + np.clip(1 - x / 22, 0, 1) * 0.20 + np.clip(1 - nearest / 10, 0, 1) * 0.14
    board = CORK.copy()
    board.paste(Image.fromarray(np.clip(surface * (1 - np.clip(shade, 0, 0.6))[..., None], 0, 255).astype("uint8")), (LEFT, TOP))
    return board


for name, surface in (("darkCork", dark_cork()), ("felt", felt()), ("chalk", chalk()), ("linen", linen()), ("white", white())):
    in_frame(surface).save(RES / f"board_{name}.jpg", quality=88)
print("done")
