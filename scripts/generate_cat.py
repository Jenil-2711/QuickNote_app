#!/usr/bin/env python3
"""Draws the kitten and its house from scratch (no photos, no downloads).

Usage:  python3 scripts/generate_cat.py
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/cat_<colour>.png   every pose of a kitten on one sheet
        Sources/CozyQuickNoteDesk/Resources/cat_bow.png        the bow for each pose, white; the app colours it
        Sources/CozyQuickNoteDesk/Resources/cat_house.png, cat_step.png, cat_bell.png, cat_ledge.png
        Sources/CozyQuickNoteDesk/Resources/item_cushion.png, cat_ball.png   nearly white; the app colours them
        Sources/CozyQuickNoteDesk/Models/CatSheet.swift        where each pose is on the sheet

Fur is drawn hair by hair: each part of the kitten is a shape with a map of colours, a direction in which its
hairs grow, and long loose hairs along its edge.
"""
import functools
import math
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio_lib import wood  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Sources/CozyQuickNoteDesk/Resources"
S = 3                                   # drawn three times as large as the numbers below
CELL = (372, 352)                       # one pose on the sheet, in pixels
FOOT = 344                              # the feet stand here in the cell
SCALE = 0.9                             # pixels on the sheet for one unit of the drawing
LONG = 0.76                             # the long poses are this much smaller, so that they fit into a cell
COLUMNS = 4
STEPS = 6                               # pictures for one round of walking
LONG_POSES = ("lie", "lieBlink", "lieHappy", "flat", "roll", "reach", "rollHappy", "window", "windowTail")
POSES = ["sit", "blink", "happy", "sleep"] + [f"walk{i}" for i in range(STEPS)] + ["peek", "doze",
         "lie", "lieBlink", "lieHappy", "flat", "roll", "reach", "rollHappy", "window", "windowTail"]

COLOURS = {
    "cream": dict(base=(236, 206, 168), stripe=(196, 150, 104), light=(252, 240, 222), iris=(92, 74, 48), nose=(206, 120, 112), stripes=0.45),
    "ginger": dict(base=(232, 160, 92), stripe=(196, 104, 46), light=(252, 232, 204), iris=(128, 112, 46), nose=(222, 128, 116), stripes=0.75),
    "silver": dict(base=(188, 186, 184), stripe=(104, 102, 106), light=(240, 238, 234), iris=(88, 108, 92), nose=(176, 112, 106), stripes=0.8),
    "snow": dict(base=(244, 240, 234), stripe=(226, 216, 204), light=(254, 252, 249), iris=(96, 132, 156), nose=(230, 152, 150), stripes=0.3),
    "siamese": dict(base=(240, 228, 210), stripe=(214, 194, 170), light=(250, 243, 232), iris=(88, 148, 206), nose=(88, 62, 56), stripes=0.2,
                    points=(96, 72, 62)),
    "black": dict(base=(66, 60, 64), stripe=(44, 40, 44), light=(92, 84, 88), iris=(176, 148, 60), nose=(92, 70, 72), stripes=0.4),
    "calico": dict(base=(248, 242, 232), stripe=(236, 226, 212), light=(254, 250, 245), iris=(110, 116, 62), nose=(224, 144, 138), stripes=0.2,
                   patches=((222, 140, 72), (74, 62, 60))),
    "tabby": dict(base=(170, 136, 102), stripe=(92, 66, 48), light=(232, 212, 186), iris=(116, 124, 62), nose=(170, 98, 86), stripes=0.85),
}


# ------------------------------------------------------------ tools
def curve(points, steps=12, closed=True):
    """A soft line through the points."""
    p, n, out = [np.array(q, float) for q in points], len(points), []
    for i in range(n if closed else n - 1):
        if closed:
            a, b, c, d = p[i - 1], p[i], p[(i + 1) % n], p[(i + 2) % n]
        else:
            a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, n - 1)]
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    return out


def mix(colours, other, amount):
    return colours * (1 - amount[..., None]) + np.array(other, float) * amount[..., None]


def scaled(points, dy=0):
    return [(x * S, (y + dy) * S) for x, y in points]


def darken(image, shape, strength, blur=7, down=0):
    """The soft shadow that `shape` throws on `image`."""
    shadow = np.asarray(shape.filter(ImageFilter.GaussianBlur(blur * S)), float) / 255
    a = np.asarray(image, float).copy()
    a[..., :3] *= (1 - strength * np.roll(shadow, down * S, 0))[..., None]
    return Image.fromarray(a.astype(np.uint8), "RGBA")


class Fur:
    """A canvas for one part of the kitten after another. `top` moves everything down."""

    def __init__(self, width, height, seed, top=0):
        self.w, self.h, self.top = width * S, height * S, top
        self.rgb = Image.new("RGB", (self.w, self.h), (128, 110, 90))
        self.alpha = np.zeros((self.h, self.w))
        self.r = np.random.RandomState(seed)
        y, x = np.mgrid[0:self.h, 0:self.w] / S
        self.x, self.y = x, y - top

    def plain(self, colour):
        return np.ones((self.h, self.w, 3)) * np.array(colour, float)

    def spot(self, x, y, rx, ry, edge=1.3):
        return np.exp(-(((self.x - x) / rx) ** 2 + ((self.y - y) / ry) ** 2) ** edge)

    def stripes(self, lines, blur=1.6):
        image = Image.new("L", (self.w, self.h), 0)
        d = ImageDraw.Draw(image)
        for points, width in lines:
            d.line(scaled(curve(points, 8, False), self.top), fill=255, width=max(1, int(width * S)), joint="curve")
        return np.asarray(image.filter(ImageFilter.GaussianBlur(blur * S)), float) / 255

    def part(self, outline, colours, angle, length, density=2.6, round_=16, first=None, shadow=0.45, wild=0.25, thick=1.0, dark=0.62, loose=True):
        """`angle(x, y)` is where hairs point; `first(x, y)` is large for hairs that are drawn first (lie below)."""
        mask = Image.new("L", (self.w, self.h), 0)
        ImageDraw.Draw(mask).polygon(scaled(outline, self.top), fill=255)
        a = np.asarray(mask, float) / 255
        soft = np.asarray(mask.filter(ImageFilter.GaussianBlur(round_ * S / 2)), float) / 255
        soft /= max(soft.max(), 1e-6)
        gy, gx = np.gradient(soft)
        light = np.clip(0.80 + 0.30 * soft - (gx * 0.5 + gy * 0.85) * round_ * S * 0.5, dark, 1.13)

        picture = np.asarray(self.rgb, float).copy()
        cast = np.roll(np.asarray(mask.filter(ImageFilter.GaussianBlur(4 * S)), float) / 255, 3 * S, 0) * (1 - a) * shadow * self.alpha
        picture *= (1 - cast)[..., None]
        edge = np.asarray(mask.filter(ImageFilter.GaussianBlur(1.2 * S)), float) / 255
        edge = np.where(self.alpha > 0, edge, a) * (a > 0)
        lit = np.clip(colours * light[..., None], 0, 255)
        picture = picture * (1 - edge[..., None]) + lit * 0.93 * edge[..., None]
        image = Image.fromarray(picture.astype(np.uint8)).copy()
        alpha = Image.fromarray((np.maximum(self.alpha, a) * 255).astype(np.uint8)).copy()
        d, da = ImageDraw.Draw(image, "RGBA"), ImageDraw.Draw(alpha)

        ys, xs = np.nonzero(a > 0.5)
        n = int(len(ys) / (S * S) * density)
        pick = self.r.randint(0, len(ys), n)
        xs, ys = xs[pick], ys[pick]
        ux, uy = xs / S, ys / S - self.top
        order = np.argsort(-first(ux, uy)) if first else np.argsort(-ys)
        xs, ys, ux, uy = xs[order], ys[order], ux[order], uy[order]
        turn = angle(ux, uy) + self.r.normal(0, 0.20, n)
        size = (length(ux, uy) if callable(length) else length) * S * self.r.uniform(0.55, 1.1, n)
        shade, bend = self.r.normal(1, 0.13, n), self.r.normal(0, wild, n)
        for x, y, t, q, v, c in zip(xs, ys, turn, size, shade, bend):
            colour = tuple(int(z) for z in np.clip(lit[y, x] * v + (10 if v > 1.1 else 0), 0, 255))
            x1, y1 = x + math.cos(t) * q * 0.55, y + math.sin(t) * q * 0.55
            x2, y2 = x1 + math.cos(t + c) * q * 0.45, y1 + math.sin(t + c) * q * 0.45
            d.line((x, y, x1, y1), fill=colour + (150,), width=max(1, round(S * 0.62 * thick)))
            d.line((x1, y1, x2, y2), fill=colour + (120,), width=max(1, round(S * 0.36 * thick)))
            if loose:                                      # hairs that reach past the edge
                for (px, py), (qx, qy), value, width in (((x, y), (x1, y1), 255, S * 0.5 * thick), ((x1, y1), (x2, y2), 190, 1)):
                    if alpha.getpixel((min(self.w - 1, max(0, int(qx))), min(self.h - 1, max(0, int(qy))))) < value:
                        da.line((px, py, qx, qy), fill=value, width=max(1, round(width)))
        self.rgb, self.alpha = image, np.asarray(alpha, float) / 255

    def wisps(self, along, colours, angle, length, count, thick=1.0):
        """Long, fine, loose hairs."""
        image, points = self.rgb.copy(), np.array(along)
        more = Image.new("L", (self.w, self.h), 0)
        d, da = ImageDraw.Draw(image, "RGBA"), ImageDraw.Draw(more)
        for _ in range(count):
            x, y = (points[self.r.randint(len(points))] + (0, self.top)) * S + self.r.normal(0, 3 * S, 2)
            t = float(angle(np.array(x / S), np.array(y / S - self.top))) + self.r.normal(0, 0.30)
            q, c = length * S * self.r.uniform(0.5, 1.15), self.r.normal(0, 0.35)
            at = colours[int(min(max(y, 0), self.h - 1)), int(min(max(x, 0), self.w - 1))]
            colour = tuple(int(v) for v in np.clip(at * self.r.uniform(0.90, 1.10) + 8, 0, 255))
            x, y = x - math.cos(t) * q * 0.25, y - math.sin(t) * q * 0.25
            for k in range(4):
                nx, ny = x + math.cos(t + c * (k + 1) / 4) * q / 4, y + math.sin(t + c * (k + 1) / 4) * q / 4
                width = max(1, round((1.9 - 0.4 * k) * thick))
                d.line((x, y, nx, ny), fill=colour + (190 - 28 * k,), width=width)
                da.line((x, y, nx, ny), fill=215 - 42 * k, width=width)
                x, y = nx, ny
        self.rgb, self.alpha = image, np.maximum(self.alpha, np.asarray(more, float) / 255)

    def paint(self, draw):
        """Anything that is not fur; `draw(d, image)` uses the same numbers, times S."""
        image = self.rgb.crop((0, self.top * S, self.w, self.h))
        draw(ImageDraw.Draw(image, "RGBA"), image)
        whole = self.rgb.copy()
        whole.paste(image, (0, self.top * S))
        self.rgb = whole

    def image(self):
        out = self.rgb.convert("RGBA")
        out.putalpha(Image.fromarray((self.alpha * 255).astype(np.uint8)))
        return out


def straight(value):
    return lambda x, y: value + 0 * x


# ------------------------------------------------------------ the head: 310 x 270, its middle at 155
HEAD = (310, 270)
HX, HY = 155, 112


def ear(side, *points):
    return curve([(HX + side * x, y) for x, y in points], 10)


@functools.lru_cache(None)
def head(name, eyes):
    c = COLOURS[name]
    f = Fur(*HEAD, seed=3, top=40)
    points, dark_face = c.get("points"), c["base"][0] < 100
    base, away = f.plain(c["base"]), lambda x, y: np.arctan2(y - (HY + 16), x - HX)

    lines = [([(HX + s * q, 42 - q * 0.1), (HX + s * q * 0.9, 64), (HX + s * q * 0.6, 88)], 6.2 - 0.14 * q) for s in (-1, 1) for q in (5, 15, 25)]
    lines += [([(HX + s * 52, 104), (HX + s * 66, 104), (HX + s * 82, 98)], 4) for s in (-1, 1)]
    lines += [([(HX + s * 50, 118), (HX + s * 66, 122), (HX + s * 82, 122)], 3.6) for s in (-1, 1)]
    m = mix(base, c["stripe"], f.stripes(lines, 2.2) * c["stripes"])
    if points:
        m = mix(m, points, np.clip(f.spot(HX, 124, 34, 30, 1.4) * 0.95 + f.spot(HX, 96, 16, 34, 1.2) * 0.5, 0, 1) * 0.85)
    if "patches" in c:
        m = mix(m, c["patches"][0], f.spot(HX - 52, 76, 44, 42, 2.2))
        m = mix(m, c["patches"][1], f.spot(HX + 54, 70, 42, 38, 2.2))
    if not points:
        m = mix(m, c["light"], np.clip(f.spot(HX, 141, 31, 21, 1.6) + f.spot(HX, 112, 9, 26, 1.4) * 0.7, 0, 1))
    for s in (-1, 1):
        m = mix(m, c["light"], f.spot(HX + s * 31, 96, 15, 7) * (0.1 if points else 0.55))
        m = mix(m, tuple(v * 0.62 for v in c["stripe"]), f.spot(HX + s * 31, 116, 20, 18, 2.0) * 0.28)

    outline = curve([(HX - 22, 38), (HX + 22, 38), (HX + 60, 52), (HX + 82, 84), (HX + 90, 118), (HX + 74, 148), (HX + 42, 166), (HX, 172),
                     (HX - 42, 166), (HX - 74, 148), (HX - 90, 118), (HX - 82, 84), (HX - 60, 52)], 10)
    f.part(outline, m, away, lambda x, y: 6 + 31 * np.clip(np.hypot((x - HX) / 90, (y - HY) / 66) - 0.38, 0, 1), 2.7, 26,
           first=lambda x, y: np.hypot(x - HX, y - (HY + 16)), dark=0.72)
    f.wisps(outline, m, away, 34, 560)
    f.wisps([p for p in outline if p[1] > 112 and abs(p[0] - HX) > 38], m, lambda x, y: np.arctan2(y - (HY - 8), x - HX), 46, 300, 1.15)      # cheeks

    for s in (-1, 1):
        outer = ear(s, (24, 62), (42, 26), (68, 0), (84, 28), (89, 78), (56, 88))
        colour, up = f.plain(points or c["base"]), lambda x, y, s=s: np.arctan2(y - 95, x - (HX + s * 50))
        f.part(outer, colour, up, 9, 2.2, 8, shadow=0.2)
        f.wisps(outer, colour, up, 15, 60)
        pink = f.plain((150, 112, 104) if points else (236, 176, 164))
        pink = mix(pink, pink[0, 0] * 0.72, f.spot(HX + s * 58, 72, 20, 16))
        f.part(ear(s, (37, 68), (49, 38), (66, 14), (77, 38), (79, 74), (56, 82)), pink,
               lambda x, y, s=s: np.arctan2(y - 90, x - (HX + s * 56)), 4, 0.9, 7, shadow=0, loose=False)

        def tuft(d, image, s=s):
            for q in range(64):
                x, y = HX + s * (36 + q * 0.30 + f.r.uniform(-3, 3)), 76 + f.r.uniform(-8, 6)
                t, size = -math.pi / 2 + s * f.r.uniform(0, 0.95), f.r.uniform(20, 46)
                colour = tuple(int(v * f.r.uniform(0.94, 1)) for v in c["light"])
                d.line((x * S, y * S, (x + math.cos(t) * size * 0.6) * S, (y + math.sin(t) * size * 0.6) * S,
                        (x + math.cos(t + s * 0.25) * size) * S, (y + math.sin(t + s * 0.25) * size) * S), fill=colour + (170,), width=2)
        f.paint(tuft)
    for s in (-1, 1):
        f.wisps(ear(s, (22, 72), (40, 84), (62, 90), (86, 88), (62, 90), (40, 84)), m, lambda x, y: np.arctan2(y - (HY + 30), x - HX), 26, 190)

    def face(d, image):
        ink = (214, 196, 170, 230) if dark_face else (58, 38, 32, 245)
        for s in (-1, 1):
            ex, ey, r = HX + s * 32, 115, 17.5

            def disc(target, half_w, half_h, fill, dx=0.0, dy=0.0):
                target.ellipse(((ex + dx - half_w) * S, (ey + dy - half_h) * S, (ex + dx + half_w) * S, (ey + dy + half_h) * S), fill=fill)
            if eyes == "open":
                disc(d, r + 2.2, r + 1.7, (42, 28, 24, 235))
                ball = Image.new("RGBA", image.size)
                b = ImageDraw.Draw(ball)
                for q in range(26):
                    disc(b, r * (1 - q / 83), r * (1 - q / 83), tuple(int(v * (0.55 + 0.03 * q)) for v in c["iris"]) + (255,))
                disc(b, r * 0.78, r * 0.80, (16, 12, 14, 255))
                ball = ball.filter(ImageFilter.GaussianBlur(0.5 * S))
                image.paste(ball, (0, 0), ball)
                d.chord(((ex - r * 0.86) * S, (ey - r * 0.2) * S, (ex + r * 0.86) * S, (ey + r * 0.92) * S), 25, 155,
                        fill=tuple(min(255, int(v * 1.35 + 20)) for v in c["iris"]) + (95,))
                disc(d, 4.3, 4.3, (255, 255, 255, 250), -5.2, -7.2)
                disc(d, 2.2, 2.2, (255, 255, 255, 190), 6.2, 6.2)
                d.arc(((ex - r - 1.6) * S, (ey - r - 1.4) * S, (ex + r + 1.6) * S, (ey + r + 1.6) * S), 190, 350, fill=(30, 20, 18, 255), width=int(1.8 * S))
            else:
                up, down, arc = (4, 18, (200, 340)) if eyes == "happy" else (14, 8, (22, 158))
                d.arc(((ex - 15) * S, (ey - up) * S, (ex + 15) * S, (ey + down) * S), *arc, fill=ink, width=int(2.6 * S))
        d.polygon(scaled(curve([(HX - 8, 132), (HX, 130.5), (HX + 8, 132), (HX + 4.5, 137.5), (HX, 140.5), (HX - 4.5, 137.5)], 8)), fill=c["nose"] + (255,))
        d.ellipse(((HX - 4.5) * S, 132 * S, (HX + 0.5) * S, 134.4 * S), fill=(255, 255, 255, 105))
        mouth = (190, 168, 150, 190) if dark_face else (84, 54, 48, 225)
        d.line((HX * S, 140 * S, HX * S, 144 * S), fill=mouth, width=int(1.2 * S))
        d.arc(((HX - 13) * S, 136 * S, HX * S, 150 * S), 18, 120, fill=mouth, width=int(1.5 * S))
        d.arc((HX * S, 136 * S, (HX + 13) * S, 150 * S), 60, 162, fill=mouth, width=int(1.5 * S))
        for s in (-1, 1):
            d.ellipse(((HX + s * 52 - 12) * S, 134 * S, (HX + s * 52 + 12) * S, 146 * S), fill=(240, 140, 140, 26))
            for q, (dy, size) in enumerate(((-9, 52), (-2, 58), (6, 54), (13, 44))):
                x, y = HX + s * (16 + q), 141 + q * 1.6
                d.line(scaled(curve([(x, y), (x + s * size * 0.55, y + dy * 0.45 - 3), (x + s * size, y + dy + 3)], 10, False)), fill=(255, 252, 246, 185), width=2)
    f.paint(face)
    return f.image()


def bow():
    """White, on the same canvas as the head; the app multiplies it with a colour."""
    image = Image.new("RGBA", (HEAD[0] * S, HEAD[1] * S))
    d = ImageDraw.Draw(image)
    middle, shade, bright = (232, 232, 232, 255), (182, 182, 182, 255), (255, 255, 255, 255)
    x, y = HX + 40, 48 + 40
    for s in (-1, 1):
        d.polygon(scaled(curve([(x + s * 2, y + 2), (x + s * 9, y + 13), (x + s * 13, y + 25), (x + s * 19, y + 21), (x + s * 8, y + 2)], 8)), fill=shade)
        d.polygon(scaled(curve([(x, y), (x + s * 9, y - 11), (x + s * 23, y - 13), (x + s * 26, y), (x + s * 21, y + 10), (x + s * 8, y + 6)], 8)), fill=middle, outline=shade)
        d.polygon(scaled(curve([(x + s * 7, y - 6), (x + s * 18, y - 9), (x + s * 21, y - 4), (x + s * 9, y - 1)], 8)), fill=bright)
        d.line(scaled(curve([(x + s * 4, y + 1), (x + s * 12, y + 1), (x + s * 18, y + 3)], 6, False)), fill=shade, width=3)
    d.ellipse(((x - 5) * S, (y - 5.5) * S, (x + 5) * S, (y + 5.5) * S), fill=bright, outline=shade)
    return image


# ------------------------------------------------------------ bodies; each returns (size, body, tail in front, angle and place of the head)
def tail_colours(f, c, lines, blur=2.0):
    if "points" in c:
        return f.plain(c["points"])
    if "patches" in c:
        return f.plain(c["patches"][1])
    return mix(f.plain(c["base"]), c["stripe"], f.stripes(lines, blur) * c["stripes"])


@functools.lru_cache(None)
def sitting(name):
    c = COLOURS[name]
    f, x0 = Fur(290, 342, seed=5), 126
    paws = c.get("points") or c["light"]
    down = lambda x, y: math.pi / 2 - (x - x0) / 80                                               # noqa: E731
    t = tail_colours(f, c, [([(186, 300), (190, 322)], 7), ([(208, 292), (218, 314)], 7), ([(222, 272), (242, 282)], 7), ([(224, 250), (244, 250)], 7)])
    f.part(curve([(150, 300), (182, 298), (208, 286), (222, 262), (224, 238), (234, 226), (246, 240), (248, 268), (236, 298), (208, 316), (170, 322), (146, 320)], 10),
           t, lambda x, y: np.where(y > 280, -0.15, -1.35) + 0 * x, 27, 3.2, 12, first=lambda x, y: -(x + 320 - y), shadow=0.3)
    f.wisps(curve([(222, 262), (228, 238), (238, 228), (248, 250), (250, 270), (238, 298), (214, 316)], 8), t,
            lambda x, y: np.where(y > 290, 0.3, -1.2 + (x - 236) / 22), 30, 260)
    m = mix(f.plain(c["base"]), c["stripe"],
            f.stripes([([(x0 + s * 58, q), (x0 + s * 74, q + 10), (x0 + s * 84, q + 26)], 7) for s in (-1, 1) for q in (196, 222, 248)], 2.4) * c["stripes"])
    if "patches" in c:
        m = mix(mix(m, c["patches"][0], f.spot(x0 + 62, 230, 44, 44, 2)), c["patches"][1], f.spot(x0 - 66, 262, 38, 44, 2))
    f.part(curve([(x0 - 46, 150), (x0 + 46, 150), (x0 + 64, 186), (x0 + 80, 230), (x0 + 88, 276), (x0 + 78, 308), (x0, 316), (x0 - 78, 308), (x0 - 88, 276),
                  (x0 - 80, 230), (x0 - 64, 186)], 10), m, down, 22, 3.0, 30, dark=0.70)
    for s in (-1, 1):
        f.wisps(curve([(x0 + s * x, y) for x, y in ((64, 186), (80, 230), (88, 276), (80, 300), (88, 276), (80, 230))], 8), m, down, 32, 210)
    for s in (-1, 1):                                                                               # hind legs and paws
        f.part(curve([(x0 + s * x, y) for x, y in ((38, 250), (66, 238), (90, 262), (92, 298), (72, 316), (40, 314))], 10), m,
               straight(math.pi / 2 - s * 0.75), 14, 2.2, 18, shadow=0.35)
        f.part(curve([(x0 + s * x, y) for x, y in ((48, 318), (52, 306), (74, 302), (92, 310), (92, 320), (70, 325))], 8), f.plain(paws),
               straight(math.pi / 2 - s * 0.3), 5, 2, 8, shadow=0.4)
    for s in (-1, 1):                                                                               # front legs
        leg = mix(m, paws, np.clip((f.y - 288) / 22, 0, 1))
        leg = mix(leg, c["stripe"], f.stripes([([(x0 + s * 12, q), (x0 + s * 42, q + 4)], 4.5) for q in (252, 270)]) * c["stripes"] * 0.8)
        f.part(curve([(x0 + s * x, y) for x, y in ((7, 210), (40, 212), (44, 260), (44, 300), (42, 318), (24, 325), (7, 320), (5, 290))], 10), leg,
               straight(math.pi / 2), 8, 2.4, 13)

        def toes(d, image, s=s):
            for q in (-5, 4):
                d.line(scaled(curve([(x0 + s * 24 + q, 311), (x0 + s * 24 + q - 1, 317), (x0 + s * 24 + q, 322)], 6, False)), fill=(90, 62, 52, 130), width=int(1.2 * S))
        f.paint(toes)
    chest = mix(mix(f.plain(c["base"]), c["light"], np.full(f.x.shape, 0.9)), c["base"], f.spot(x0, 190, 14, 60) * 0.12)
    out = lambda x, y: math.pi / 2 - (x - x0) / 62                                                 # noqa: E731
    f.part(curve([(x0 - 56, 150), (x0 + 56, 150), (x0 + 58, 180), (x0 + 46, 212), (x0 + 24, 232), (x0, 240), (x0 - 24, 232), (x0 - 46, 212), (x0 - 58, 180)], 10),
           chest, out, 33, 3.0, 26, shadow=0.18, wild=0.6, thick=1.35)
    f.wisps(curve([(x0 - 52, 176), (x0 - 34, 216), (x0, 238), (x0 + 34, 216), (x0 + 52, 176), (x0, 226)], 8), chest, out, 38, 260, 1.2)
    # canvas, where the body is on it, tail in front, head: angle, turning point, place; foot and middle of the kitten
    return (360, 392), (f.image(), (34, 40)), None, (-9, (155, 190), (34 + x0 - 152, 16)), (365, 34 + x0)


def sleeping(name):
    c = COLOURS[name]
    f = Fur(350, 226, seed=8)
    m = mix(f.plain(c["base"]), c["stripe"],
            f.stripes([([(150 + 34 * q, 46 + abs(q - 1.6) * 9), (158 + 34 * q, 74), (156 + 34 * q, 104)], 9) for q in range(5)], 3) * c["stripes"])
    if "patches" in c:
        m = mix(mix(m, c["patches"][0], f.spot(230, 80, 50, 40, 2)), c["patches"][1], f.spot(290, 130, 34, 44, 2))
    f.part(curve([(60, 150), (74, 96), (112, 58), (170, 38), (232, 44), (284, 76), (310, 124), (304, 172), (258, 198), (160, 204), (84, 194)], 10), m,
           lambda x, y: np.arctan2(y - 170, x - 150) + 0.7, 26, 3.0, 34, dark=0.70)
    f.wisps(curve([(112, 58), (170, 38), (232, 44), (284, 76), (310, 124), (304, 172), (310, 124), (284, 76), (232, 44), (170, 38)], 8), m,
            lambda x, y: np.arctan2(y - 150, x - 190), 32, 420)
    f.part(curve([(208, 128), (240, 104), (280, 114), (300, 148), (288, 184), (246, 196), (212, 180), (200, 152)], 10), m,
           lambda x, y: np.arctan2(y - 120, x - 230) + 0.4, 14, 2.4, 24, shadow=0.35)
    g = Fur(350, 226, seed=9)
    t = tail_colours(g, c, [([(290 - 32 * q, 168 + min(q, 3) * 6), (288 - 32 * q, 210)], 8) for q in range(6)], 2.4)
    line = curve([(306, 150), (300, 180), (262, 198), (206, 203), (152, 204), (108, 196)], 10, False)
    n = len(line)
    wide = [15 - 4 * abs(q / n - 0.55) for q in range(n)]
    upper = [(x - (4 if q < n * 0.25 else 0), y - v) for q, ((x, y), v) in enumerate(zip(line, wide))]
    lower = [(x + (6 if q < n * 0.25 else 0), min(214, y + v * 0.75)) for q, ((x, y), v) in enumerate(zip(line, wide))]
    g.part(upper + [(96, 194)] + lower[::-1], t, straight(math.pi + 0.25), 22, 3.0, 11, first=lambda x, y: -x, shadow=0)
    return (410, 276), (f.image(), (40, 40)), (g.image(), (40, 40)), (6, (155, 160), (0, 20)), (256, 190)


def walking(name, p):
    """Seen from the side, the face toward us. `p` runs from 0 to 1 through one round of steps."""
    c = COLOURS[name]
    f, bob, sway = Fur(360, 280, seed=11), 2.5 * math.cos(4 * math.pi * p), math.sin(2 * math.pi * p)
    paws, base = c.get("points") or c["light"], f.plain(c["base"])
    m = mix(base, c["stripe"], f.stripes([([(166 + 30 * q, 132 + bob), (172 + 30 * q, 158 + bob), (168 + 30 * q, 184 + bob)], 8) for q in range(5)], 3) * c["stripes"])
    if "patches" in c:
        m = mix(mix(m, c["patches"][0], f.spot(220, 150, 42, 36, 2)), c["patches"][1], f.spot(284, 170, 30, 40, 2))
    t = tail_colours(f, c, [([(286, 96 - 20 * q), (322, 92 - 20 * q)], 7) for q in range(4)])
    line = curve([(284, 164 + bob), (300, 132), (300 + 3 * sway, 98), (304 + 9 * sway, 64), (296 + 13 * sway, 44)], 10, False)
    n = len(line)
    wide = [13 + 4 * math.sin(math.pi * q / n) for q in range(n)]
    f.part([(x - v, y) for (x, y), v in zip(line, wide)] + [(line[-1][0], line[-1][1] - 12)] + [(x + v, y) for (x, y), v in list(zip(line, wide))[::-1]],
           t, lambda x, y: -1.45 + (x - 300) / 30, 24, 3.2, 13, first=lambda x, y: y)

    def leg(x, start, far):
        swing, lift = 0.40 * math.sin(2 * math.pi * (p + start)), max(0, math.cos(2 * math.pi * (p + start))) * 13
        foot = (x - math.sin(swing) * 70, 262 - lift)
        knee = ((x + foot[0]) / 2 + (6 if lift > 2 else 0), (178 + bob + foot[1]) / 2)
        colours = mix(m * (0.80 if far else 1), np.array(paws, float) * (0.84 if far else 1), np.clip((f.y - (foot[1] - 24)) / 16, 0, 1))
        f.part(curve([(x - 20, 170 + bob), (x + 20, 170 + bob), (knee[0] + 15, knee[1]), (foot[0] + 12, foot[1] - 6), (foot[0] + 9, foot[1] + 5),
                      (foot[0] - 15, foot[1] + 5), (foot[0] - 16, foot[1] - 7), (knee[0] - 14, knee[1])], 8), colours, straight(math.pi / 2), 11, 2.4, 12, shadow=0.3)
    leg(166, 0.5, True)
    leg(262, 0.0, True)
    leg(150, 0.0, False)
    leg(278, 0.5, False)
    # The body lies over the upper ends of the legs, so that they grow out of its fur.
    f.part(curve([(x, y + bob) for x, y in ((118, 150), (150, 124), (210, 118), (268, 126), (302, 156), (302, 192), (262, 212), (200, 216), (146, 210), (116, 188))], 10),
           m, straight(0.85), 24, 3.0, 30, first=lambda x, y: x + y * 0.5, shadow=0.30, dark=0.70)
    f.wisps(curve([(140, 206 + bob), (200, 214 + bob), (262, 210 + bob), (300, 188 + bob), (262, 210 + bob), (200, 214 + bob)], 8), m, straight(1.25), 30, 420)
    f.wisps(curve([(150, 126 + bob), (210, 120 + bob), (268, 128 + bob), (300, 156 + bob), (268, 128 + bob), (210, 120 + bob)], 8), m, straight(-0.35), 22, 200)
    f.part(curve([(x, y + bob) for x, y in ((96, 150), (168, 150), (170, 190), (148, 214), (122, 214), (98, 192))], 10),
           mix(base, c["light"], np.full(f.x.shape, 0.9)), lambda x, y: math.pi / 2 - (x - 134) / 60, 30, 3.0, 20, shadow=0.2, wild=0.5, thick=1.2)
    return (420, 340), (f.image(), (50, 52)), None, (-5 + 1.5 * sway, (155, 190), (16, round(4 + bob))), (319, 215)


def peeking(name):
    return HEAD, None, None, (0, (155, 160), (0, 0)), (236, 155)


def around(line, wide):
    """The outline of a tail along `line`."""
    n, one, other = len(line), [], []
    for q, (x, y) in enumerate(line):
        a, b = line[min(q + 1, n - 1)], line[max(q - 1, 0)]
        dx, dy = a[0] - b[0], a[1] - b[1]
        size = math.hypot(dx, dy) or 1
        one.append((x - dy / size * wide[q], y + dx / size * wide[q]))
        other.append((x + dy / size * wide[q], y - dx / size * wide[q]))
    return one + other[::-1]


@functools.lru_cache(None)
def lying(name, flat):
    """Flat on its belly, the front legs stretched out; `flat` with its head on its paws."""
    c = COLOURS[name]
    paws, f = c.get("points") or c["light"], Fur(440, 244, seed=21)
    t = tail_colours(f, c, [([(358, 176 - 20 * q), (388, 172 - 20 * q)], 7) for q in range(3)])
    line = curve([(318, 196), (350, 200), (370, 182), (374, 152), (364, 128)], 10, False)
    f.part(around(line, [12 + 3 * math.sin(math.pi * q / len(line)) for q in range(len(line))]), t, lambda x, y: np.where(y > 188, 0.1, -1.4) + 0 * x,
           24, 3.2, 12, first=lambda x, y: -(x - y), shadow=0.3)
    m = mix(f.plain(c["base"]), c["stripe"],
            f.stripes([([(170 + 32 * q, 92 + abs(q - 2) * 4), (178 + 32 * q, 118), (174 + 32 * q, 146)], 9) for q in range(5)], 3) * c["stripes"])
    if "patches" in c:
        m = mix(mix(m, c["patches"][0], f.spot(230, 110, 50, 36, 2)), c["patches"][1], f.spot(310, 150, 34, 44, 2))
    f.part(curve([(66, 172), (90, 124), (146, 98), (216, 88), (284, 96), (328, 128), (342, 170), (330, 204), (250, 212), (150, 212), (84, 206)], 10), m,
           lambda x, y: np.arctan2(y - 190, x - 150) + 0.7, 25, 3.0, 32, dark=0.70)
    f.wisps(curve([(146, 98), (216, 88), (284, 96), (328, 128), (342, 170), (328, 128), (284, 96), (216, 88)], 8), m,
            lambda x, y: np.arctan2(y - 170, x - 190), 30, 380)
    f.part(curve([(236, 150), (266, 126), (308, 134), (328, 166), (318, 202), (272, 212), (240, 200), (228, 176)], 10), m,
           lambda x, y: np.arctan2(y - 130, x - 250) + 0.4, 14, 2.4, 24, shadow=0.35)
    f.part(curve([(206, 206), (220, 194), (258, 194), (280, 204), (274, 216), (226, 219)], 8), f.plain(paws), straight(math.pi - 0.1), 6, 2, 8, shadow=0.4)
    g = Fur(440, 244, seed=22)
    for dx, dy in ((30, -9), (0, 4)):                                                               # front legs, the far one first
        leg = mix(g.plain(c["base"]), c["stripe"], g.stripes([([(118 + dx, 176 + dy), (112 + dx, 206 + dy)], 6)]) * c["stripes"] * 0.7)
        leg = mix(leg, paws, np.clip((92 + dx - g.x) / 16, 0, 1))
        g.part(curve([(x + dx, y + dy) for x, y in ((140, 176), (104, 180), (70, 186), (56, 197), (62, 210), (86, 215), (120, 212), (146, 206))], 10), leg,
               straight(math.pi + 0.12), 9, 2.6, 12, shadow=0.35)

        def toes(d, image, dx=dx, dy=dy):
            for q in (-5, 3):
                d.line(scaled(curve([(70 + dx, 199 + dy + q), (64 + dx, 200 + dy + q), (59 + dx, 201 + dy + q)], 6, False)), fill=(90, 62, 52, 120), width=int(1.2 * S))
        g.paint(toes)
    return (490, 312), (f.image(), (40, 62)), (g.image(), (40, 62)), (3, (155, 160), (-2, 28)) if flat else (-5, (155, 160), (-2, 4)), (291, 236)


@functools.lru_cache(None)
def rolling(name, reach):
    """On its back, its paws in the air; `reach` moves the front paws up and the hind paws down."""
    c = COLOURS[name]
    paws, f = c.get("points") or c["light"], Fur(460, 250, seed=23)
    t = tail_colours(f, c, [([(330 + 18 * q, 196), (326 + 18 * q, 224)], 7) for q in range(4)])
    line = curve([(300, 204), (340, 212), (376, 208), (402, 190)], 10, False)
    f.part([(x, y - 12) for x, y in line] + [(414, 184)] + [(x, y + 11) for x, y in line[::-1]], t, straight(-0.1), 24, 3.2, 12,
           first=lambda x, y: x, shadow=0.3)
    m = mix(f.plain(c["base"]), c["stripe"], f.stripes([([(170 + 34 * q, 206), (178 + 34 * q, 186)], 8) for q in range(5)], 3) * c["stripes"])
    if "patches" in c:
        m = mix(m, c["patches"][0], f.spot(270, 190, 44, 30, 2))

    def leg(x0, y0, x1, y1, wide, far):
        dim = 0.86 if far else 1
        colours = mix(m * dim, np.array(paws, float) * dim, np.clip((y1 + 22 - f.y) / 12, 0, 1))
        size = math.hypot(x1 - x0, y1 - y0)
        ux, uy = (x1 - x0) / size, (y1 - y0) / size
        nx, ny, mx, my = -uy * wide, ux * wide, (x0 + x1) / 2, (y0 + y1) / 2
        f.part(curve([(x0 + nx * 1.2, y0 + ny * 1.2), (mx + nx, my + ny), (x1 + nx, y1 + ny), (x1 + ux * wide * 0.9, y1 + uy * wide * 0.9), (x1 - nx, y1 - ny),
                      (mx - nx, my - ny), (x0 - nx * 1.2, y0 - ny * 1.2)], 10), colours, straight(math.atan2(-uy, -ux)), 9, 2.5, 12, shadow=0.3)
    leg(214, 160, 222, 98 - reach, 15, True)
    leg(318, 166, 346, 110 + reach * 0.6, 18, True)
    f.part(curve([(120, 186), (140, 150), (190, 132), (256, 130), (314, 144), (340, 178), (332, 212), (270, 226), (180, 226), (130, 214)], 10), m,
           lambda x, y: np.arctan2(y - 120, x - 220), 24, 3.0, 30, dark=0.70)
    belly, up = mix(f.plain(c["base"]), c["light"], np.full(f.x.shape, 0.92)), lambda x, y: -math.pi / 2 + (x - 230) / 110
    f.part(curve([(136, 176), (152, 150), (196, 135), (256, 133), (306, 146), (322, 170), (284, 186), (210, 190), (156, 192)], 10), belly, up, 26, 3.0, 24,
           shadow=0.1, wild=0.6, thick=1.3, dark=0.84)
    f.wisps(curve([(152, 150), (196, 135), (256, 133), (306, 146), (256, 133), (196, 135)], 8), belly, up, 24, 300, 1.2)
    leg(176, 172, 178, 106 + reach, 16, False)
    leg(290, 182, 306, 118 - reach * 0.5, 20, False)

    def pads(d, image):
        pink, x, y = (120, 90, 84, 235) if "points" in c else (226, 150, 142, 235), 306, 118 - reach * 0.5
        d.ellipse(((x - 6) * S, (y - 3) * S, (x + 6) * S, (y + 7) * S), fill=pink)
        for dx, dy in ((-8, -7), (0, -10), (8, -7)):
            d.ellipse(((x + dx - 2.7) * S, (y + dy - 2.7) * S, (x + dx + 2.7) * S, (y + dy + 2.7) * S), fill=pink)
    f.paint(pads)
    return (570, 330), (f.image(), (96, 76)), None, (66, (155, 152), (-8, 64)), (314, 279)


HANGS = 126                             # how far the tail hangs below the ledge, in units of the drawing


@functools.lru_cache(None)
def at_window(name, sway):
    """Asleep on the ledge, seen from behind; its tail hangs over the edge, at y = 232."""
    c = COLOURS[name]
    points, f, x0 = c.get("points"), Fur(260, 430, seed=31, top=34), 118
    base = f.plain(c["base"])
    m = mix(base, c["stripe"], f.stripes([([(x0 + s * q, 58), (x0 + s * q * 0.9, 80), (x0 + s * q * 0.7, 106)], 5.4 - 0.1 * q) for s in (-1, 1) for q in (5, 16, 27)], 2.2) * c["stripes"])
    if "patches" in c:
        m = mix(mix(m, c["patches"][0], f.spot(x0 + 36, 78, 34, 32, 2.2)), c["patches"][1], f.spot(x0 - 40, 80, 32, 30, 2.2))
    for s in (-1, 1):                                                                               # ears from behind: only fur
        ear_ = curve([(x0 + s * x, y) for x, y in ((18, 78), (32, 48), (51, 28), (66, 52), (69, 88), (43, 98))], 10)
        colour = mix(f.plain(points or c["base"]), tuple(v * 0.8 for v in (points or c["stripe"])), f.spot(x0 + s * 50, 58, 18, 32) * 0.5)
        up = lambda x, y, s=s: np.arctan2(y - 104, x - (x0 + s * 38))                               # noqa: E731
        f.part(ear_, colour, up, 9, 2.6, 8, shadow=0.2)
        f.wisps(ear_, colour, up, 14, 90)
    head_ = curve([(x0 - 19, 60), (x0 + 19, 60), (x0 + 50, 71), (x0 + 67, 97), (x0 + 72, 122), (x0 + 58, 148), (x0, 162), (x0 - 58, 148), (x0 - 72, 122), (x0 - 67, 97), (x0 - 50, 71)], 10)
    away = lambda x, y: np.arctan2(y - 104, x - x0)                                                 # noqa: E731
    f.part(head_, m, away, lambda x, y: 7 + 22 * np.clip(np.hypot((x - x0) / 72, (y - 112) / 54) - 0.3, 0, 1), 2.8, 22, first=lambda x, y: np.hypot(x - x0, y - 106), dark=0.70)
    f.wisps(head_, m, away, 26, 480)
    lines = [([(x0 + s * q, 126 + q * 0.12), (x0 + s * (q + 9), 164), (x0 + s * (q + 8), 206)], 7) for s in (-1, 1) for q in (20, 46, 70)]
    b = mix(base, c["stripe"], f.stripes(lines + [([(x0, 120), (x0 + 2, 164), (x0, 214)], 7.5)], 2.6) * c["stripes"])
    if "patches" in c:
        b = mix(mix(b, c["patches"][0], f.spot(x0 - 44, 172, 36, 38, 2)), c["patches"][1], f.spot(x0 + 54, 180, 32, 40, 2))
    body = curve([(x0 - 40, 126), (x0, 114), (x0 + 40, 126), (x0 + 70, 154), (x0 + 87, 194), (x0 + 84, 226), (x0 + 44, 236), (x0 - 44, 236), (x0 - 84, 226), (x0 - 87, 194), (x0 - 70, 154)], 10)
    down = lambda x, y: np.arctan2(y - 60, (x - x0) * 1.1)                                          # noqa: E731
    f.part(body, b, down, 23, 3.1, 30, shadow=0.42, dark=0.68)
    f.wisps(body, b, down, 27, 600)
    g, k = Fur(260, 430, seed=32, top=34), sway
    line = curve([(x0 + 40, 206), (x0 + 55, 230), (x0 + 60 + 3 * k, 262), (x0 + 57 + 8 * k, 296), (x0 + 63 + 14 * k, 326), (x0 + 76 + 18 * k, 340)], 10, False)
    t = tail_colours(g, c, [([(x0 + 36 + 2 * q + 4 * k, 246 + 21 * q), (x0 + 86 + 2 * q + 4 * k, 248 + 21 * q)], 7) for q in range(4)])
    g.part(around(line, [12.5 + 3 * math.sin(math.pi * q / len(line)) for q in range(len(line))]), t, lambda x, y: math.pi / 2 - 0.1 + 0 * x, 23, 3.3, 11,
           first=lambda x, y: y, shadow=0.2)
    g.wisps(line, t, straight(math.pi / 2), 25, 210)
    return (280, 470), (f.image(), (10, 6)), (g.image(), (10, 6)), None, (272 + HANGS, 10 + x0)


def build(pose, name, only_bow=False):
    kind = "walk" if pose.startswith("walk") else pose
    size, body, front, turn, (foot, middle) = {
        "sit": sitting, "blink": sitting, "happy": sitting, "sleep": sleeping, "peek": peeking, "doze": peeking,
        "walk": lambda n: walking(n, int(pose[4:]) / STEPS),
        "lie": lambda n: lying(n, False), "lieBlink": lambda n: lying(n, False), "lieHappy": lambda n: lying(n, False), "flat": lambda n: lying(n, True),
        "roll": lambda n: rolling(n, 0), "reach": lambda n: rolling(n, 12), "rollHappy": lambda n: rolling(n, 6),
        "window": lambda n: at_window(n, 0), "windowTail": lambda n: at_window(n, 1)}[kind](name)
    scale = SCALE * (LONG if kind in LONG_POSES else 1)
    canvas = Image.new("RGBA", (size[0] * S, size[1] * S))

    def turned(image):
        angle, pivot, place = turn
        layer = Image.new("RGBA", canvas.size)
        x, y = place[0] * S, place[1] * S
        image = image.rotate(angle, Image.BICUBIC, center=(pivot[0] * S, pivot[1] * S))
        layer.alpha_composite(image.crop((max(0, -x), max(0, -y), image.width, image.height)), (max(0, x), max(0, y)))
        return layer
    if only_bow:
        if turn:
            canvas = turned(bow())                                              # from behind there is no bow to be seen
    else:
        if body:
            canvas.alpha_composite(body[0], (body[1][0] * S, body[1][1] * S))
        eyes = {"blink": "closed", "sleep": "closed", "doze": "closed", "happy": "happy", "lieBlink": "closed", "lieHappy": "happy", "flat": "closed",
                "rollHappy": "happy"}.get(kind, "open")

        def lay_head(canvas):
            top = turned(head(name, eyes))
            canvas = darken(canvas, top.getchannel("A"), 0.40, down=9)
            canvas.alpha_composite(top)
            return canvas
        on_paws = kind in ("lie", "lieBlink", "lieHappy", "flat")                # the head lies over the front legs
        if turn and not on_paws:
            canvas = lay_head(canvas)
        if front:
            over = Image.new("RGBA", canvas.size)
            over.alpha_composite(front[0], (front[1][0] * S, front[1][1] * S))
            canvas = darken(canvas, over.getchannel("A"), 0.32, 5, -3)
            canvas.alpha_composite(over)
        if on_paws:
            canvas = lay_head(canvas)
    if kind in ("peek", "doze"):
        canvas = canvas.crop((0, 0, canvas.width, foot * S))                   # the edge of the door hides the rest
    small = canvas.resize((round(canvas.width / S * scale), round(canvas.height / S * scale)), Image.LANCZOS)
    cell = Image.new("RGBA", CELL)
    x, y = round(CELL[0] / 2 - middle * scale), round(FOOT - foot * scale)
    cell.alpha_composite(small.crop((max(0, -x), max(0, -y), min(small.width, CELL[0] - x), min(small.height, CELL[1] - y))), (max(0, x), max(0, y)))
    return cell


def sheet(name):
    rows = math.ceil(len(POSES) / COLUMNS)
    whole = Image.new("RGBA", (CELL[0] * COLUMNS, CELL[1] * rows))
    for i, pose in enumerate(POSES):
        whole.paste(build(pose, "cream" if name == "bow" else name, only_bow=name == "bow"), (CELL[0] * (i % COLUMNS), CELL[1] * (i // COLUMNS)))
    if name != "bow":
        whole = whole.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)          # a third of the size
    whole.save(RES / f"cat_{name}.png", optimize=True)


# ------------------------------------------------------------ the house on the wall
Q = 4
OAK, DARK_OAK = (214, 176, 128), (198, 156, 108)


def board(image, x0, y0, x1, y1, colour, seed, corner):
    piece = wood(int((x1 - x0) * Q), int((y1 - y0) * Q), seed=seed, base=colour, ring=16).convert("RGBA")
    mask = Image.new("L", piece.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, piece.width - 1, piece.height - 1), corner * Q, fill=255)
    image.paste(piece, (int(x0 * Q), int(y0 * Q)), mask)
    line = Image.new("RGBA", image.size)
    ImageDraw.Draw(line).rounded_rectangle((x0 * Q, y0 * Q, x1 * Q, y1 * Q), corner * Q, outline=(96, 66, 38, 150), width=Q)
    image.alpha_composite(line)


def cushion(image, x0, y0, x1, y1, colour):
    h, w = int((y1 - y0) * Q), int((x1 - x0) * Q)
    y, x = np.mgrid[0:h, 0:w].astype(float)
    light = 1.12 - 0.42 * (y / h) ** 1.5 - 0.10 * np.abs(2 * x / w - 1) ** 4 + rng_noise(h, w)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), int(h * 0.48), fill=255)
    image.paste(Image.fromarray(np.clip(np.array(colour) * light[..., None], 0, 255).astype(np.uint8)), (int(x0 * Q), int(y0 * Q)), mask)


def rng_noise(h, w):
    return np.random.RandomState(3).normal(0, 0.035, (h, w))


def house():
    """330 x 230. The sign is empty: the app writes the name on it."""
    image = Image.new("RGBA", (330 * Q, 230 * Q))
    board(image, 30, 44, 320, 214, OAK, 31, 6)
    x, half, top, floor = 196, 66, 70, 204
    door = [(x - half, floor)] + [(x + half * math.cos(math.pi + math.pi * k / 40), top + 62 + 62 * math.sin(math.pi + math.pi * k / 40)) for k in range(41)] + [(x + half, floor)]
    ImageDraw.Draw(image).polygon([((x + (px - x) * 1.10) * Q, (floor + (py - floor) * 1.07) * Q) for px, py in door], fill=(184, 142, 96, 255))
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).polygon([(px * Q, py * Q) for px, py in door], fill=255)
    fade = np.linspace(0.55, 1.25, image.height)[:, None, None] * np.ones((1, image.width, 1))
    inside = Image.fromarray(np.clip(np.array((74, 50, 36)) * fade, 0, 255).astype(np.uint8)).convert("RGBA")
    cushion(inside, x - half + 2, floor - 24, x + half - 2, floor + 4, (226, 150, 150))
    depth = np.asarray(Image.fromarray(255 - np.asarray(mask)).filter(ImageFilter.GaussianBlur(9 * Q)), float) / 255
    a = np.asarray(inside, float).copy()
    a[..., :3] *= (1 - 0.5 * depth)[..., None]
    image.paste(Image.fromarray(a.astype(np.uint8), "RGBA"), (0, 0), mask)
    board(image, 22, 208, 328, 224, DARK_OAK, 33, 5)
    board(image, 24, 36, 326, 52, DARK_OAK, 34, 5)
    cushion(image, 44, 18, 306, 40, (238, 222, 204))
    board(image, 24, 28, 38, 48, DARK_OAK, 35, 3)
    board(image, 312, 28, 326, 48, DARK_OAK, 36, 3)
    d = ImageDraw.Draw(image)
    d.rounded_rectangle((38 * Q, 110 * Q, 118 * Q, 138 * Q), 5 * Q, fill=(250, 240, 222, 255), outline=(120, 84, 52, 255), width=Q)
    for px, py, r in ((78, 166, 5.2), (69, 156, 3), (78, 152, 3), (87, 156, 3)):                    # a paw
        d.ellipse(((px - r) * Q, (py - r) * Q, (px + r) * Q, (py + r) * Q), fill=(150, 108, 70, 255))
    return image.resize((330 * 2, 230 * 2), Image.LANCZOS)


def step():
    image = Image.new("RGBA", (126 * Q, 44 * Q))
    board(image, 43, 14, 81, 42, DARK_OAK, 41, 8)
    board(image, 4, 10, 122, 24, OAK, 42, 5)
    cushion(image, 9, 3, 117, 13, (238, 222, 204))
    return image.resize((126 * 2, 44 * 2), Image.LANCZOS)


def ledge():
    """250 x 40: a plank with a mat, on two brackets."""
    image = Image.new("RGBA", (250 * Q, 40 * Q))
    for x in (40, 176):
        board(image, x, 14, x + 34, 38, DARK_OAK, 43 + x, 7)
    board(image, 3, 9, 247, 24, OAK, 46, 5)
    cushion(image, 14, 2, 196, 12, (238, 222, 204))
    return image.resize((250 * 2, 40 * 2), Image.LANCZOS)


def desk_cushion():
    """330 x 119, plump and nearly white: the app multiplies it with a colour."""
    w, h = 330 * Q, 119 * Q
    y, x = np.mgrid[0:h, 0:w].astype(float)
    u, r = (x - w / 2) / (w / 2 * 0.985), np.random.RandomState(4)

    def noise(scale):
        small = r.rand(max(2, h // scale), max(2, w // scale))
        return np.asarray(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255 - 0.5
    top = h * 0.03 + h * 0.40 * (1 - np.sqrt(np.clip(1 - np.abs(u) ** 2.6, 0, 1))) * (1 + 0.012 * np.sin(u * 9 + 1) + 0.008 * np.sin(u * 17))
    bottom = h * 0.97 - h * 0.42 * (1 - np.sqrt(np.clip(1 - np.abs(u) ** 2.8, 0, 1)))
    inside = (y > top) & (y < bottom) & (np.abs(u) < 1)
    seam = h * 0.58 - h * 0.10 * (1 - np.sqrt(np.clip(1 - u ** 2, 0, 1)))
    above, low = (y - top) / np.maximum(1, seam - top), np.clip((y - seam) / np.maximum(1, bottom - seam), 0, 1)
    cx, cy = (x - w / 2) / (w * 0.5), (y - h * 0.30) / (h * 0.30)
    d, turn = np.hypot(cx, cy), np.arctan2(cy * 0.7, cx)
    folds = 0.045 * np.sin(turn * 11 + np.sin(turn * 3)) * np.clip(1 - np.abs(d - 0.45) / 0.45, 0, 1)
    upper = 1.10 - 0.34 * np.exp(-(d / 0.42) ** 2) + 0.07 * np.exp(-((d - 0.72) / 0.22) ** 2) + folds - 0.10 * np.clip((above - 0.75) / 0.25, 0, 1)
    lower = 0.98 - 0.52 * low ** 1.25 + 0.05 * np.sin(u * 24 + np.sin(u * 7) * 1.5) * np.clip(1 - low * 1.3, 0, 1)
    light = np.where(y < seam, upper, lower) - 0.16 * np.exp(-((y - seam) / (h * 0.012)) ** 2) - 0.22 * np.clip((np.abs(u) - 0.86) / 0.14, 0, 1) ** 2
    light = np.clip((light + noise(3) * 0.05 + noise(40) * 0.05) / 1.17, 0, 1) * 255
    image = Image.fromarray(np.dstack([light, light, light, inside * 255]).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(Q * 0.4))
    ImageDraw.Draw(image).ellipse((w / 2 - 6 * Q, h * 0.30 - 3.4 * Q, w / 2 + 6 * Q, h * 0.30 + 3.4 * Q), fill=(134, 134, 134, 255))
    return image.resize((330 * 2, 119 * 2), Image.LANCZOS)


def ball():
    """60 x 60: a furry ball of yarn, nearly white; the app gives it the colour of the wool."""
    k, size, c, radius = 8, 60 * 8, 30 * 8, 20 * 8
    r = np.random.RandomState(3)
    image = Image.new("RGBA", (size, size))
    d = ImageDraw.Draw(image)
    d.ellipse((c - radius, c - radius, c + radius, c + radius), fill=(168, 168, 168, 255))
    strands = Image.new("L", (size, size), 168)
    s = ImageDraw.Draw(strands)
    for turn in range(5):
        t = r.uniform(0, math.pi)
        for j in range(-6, 7):
            if abs(j) >= 7 - turn:
                continue
            points = []
            for q in np.linspace(-1, 1, 24):
                across = j * radius / 6.5 + math.cos(q * 1.5) * radius * 0.25
                points.append((c + math.cos(t) * radius * q - math.sin(t) * across, c + math.sin(t) * radius * q + math.cos(t) * across))
            s.line(points, fill=int(np.clip(232 - 8 * abs(j) + r.uniform(-16, 10), 0, 255)), width=int(radius * 0.13))
            s.line([(x + k * 0.8, y + k * 0.8) for x, y in points], fill=130, width=k // 2)
    y, x = np.mgrid[0:size, 0:size]
    light = np.clip(1.14 - 0.40 * (np.hypot(x - c * 0.85, y - c * 0.78) / radius) ** 2, 0.45, 1.1)
    tone = np.clip(np.asarray(strands, float) * light, 0, 255)
    a = np.asarray(image).copy()
    inside = a[..., 3] > 0
    for channel in range(3):
        a[..., channel] = np.where(inside, tone, 0)
    image = Image.fromarray(a, "RGBA")
    fluff = Image.new("RGBA", image.size)
    f = ImageDraw.Draw(fluff)
    for _ in range(5200):                                                      # short loose fibres all over, and past its edge
        t, far = r.uniform(0, 2 * math.pi), radius * math.sqrt(r.uniform(0.02, 1.04))
        px, py = c + math.cos(t) * far, c + math.sin(t) * far
        way, long = t + r.normal(0, 0.9), radius * r.uniform(0.10, 0.34)
        bend = way + r.normal(0, 0.8)
        mid = (px + math.cos(way) * long * 0.6, py + math.sin(way) * long * 0.6)
        shade = int(np.clip(r.uniform(190, 262) * (1.05 - 0.30 * ((py - c) / radius + 0.2)), 60, 255))
        f.line([(px, py), mid, (mid[0] + math.cos(bend) * long * 0.5, mid[1] + math.sin(bend) * long * 0.5)], fill=(shade, shade, shade, int(r.uniform(90, 175))), width=3)
    image.alpha_composite(fluff)
    return image.resize((180, 180), Image.LANCZOS)


def bell():
    """44 x 52, hanging from the middle of its upper edge."""
    y, x = np.mgrid[0:52 * Q, 0:44 * Q] / Q
    h = (y - 9) / 26
    r = 6 + 9 * np.clip(h, 0, 1) ** 1.6 + 3 * (h > 0.86)
    metal = (h >= 0) & (h <= 1) & (np.abs(x - 22) < r)
    light = 1.18 - 0.75 * np.abs((x - 19) / np.maximum(r, 1)) ** 1.6
    image = Image.new("RGBA", (44 * Q, 52 * Q))
    d = ImageDraw.Draw(image)
    d.line((22 * Q, 0, 22 * Q, 10 * Q), fill=(150, 60, 60, 255), width=2 * Q)
    d.ellipse((18 * Q, 33 * Q, 26 * Q, 40 * Q), fill=(150, 108, 40, 255))
    d.line((22 * Q, 39 * Q, 22 * Q, 50 * Q), fill=(196, 72, 72, 255), width=2 * Q)
    a = np.asarray(image).copy()
    a[metal] = np.dstack([np.clip(np.array((226, 176, 72)) * light[..., None], 0, 255), np.full(light.shape, 255.0)]).astype(np.uint8)[metal]
    return Image.fromarray(a, "RGBA").resize((88, 104), Image.LANCZOS)


SWIFT = f"""import CoreGraphics

/// Where each pose is on the sheets cat_<colour>.png and cat_bow.png. Generated by scripts/generate_cat.py.
enum CatPose: String, CaseIterable {{
    case {", ".join(POSES[:12])},
         {", ".join(POSES[12:])}

    static let walk: [CatPose] = [{", ".join(f".walk{i}" for i in range(STEPS))}]

    /// In pixels of the sheet, from its upper left corner.
    var cell: CGRect {{
        let i = Self.allCases.firstIndex(of: self) ?? 0
        return CGRect(x: i % {COLUMNS} * {CELL[0]}, y: i / {COLUMNS} * {CELL[1]}, width: {CELL[0]}, height: {CELL[1]})
    }}

    static let size = CGSize(width: {CELL[0]}, height: {CELL[1]})
    /// The feet stand this far above the lower edge of a cell, as a fraction of its height.
    static let foot = {(CELL[1] - FOOT) / CELL[1]:.5f}
    /// The ledge is this far above the lower edge, below the kitten and beside its tail.
    static let ledge = {(CELL[1] - FOOT + HANGS * SCALE * LONG) / CELL[1]:.5f}
    /// The long poses are drawn this much smaller, to fit into their cells.
    static let long: CGFloat = {LONG}
    var isLong: Bool {{ Self.allCases.firstIndex(of: self)! >= {POSES.index(LONG_POSES[0])} }}
}}
"""

if __name__ == "__main__":
    house().save(RES / "cat_house.png", optimize=True)
    step().save(RES / "cat_step.png", optimize=True)
    bell().save(RES / "cat_bell.png", optimize=True)
    ledge().save(RES / "cat_ledge.png", optimize=True)
    desk_cushion().save(RES / "item_cushion.png", optimize=True)
    ball().save(RES / "cat_ball.png", optimize=True)
    (ROOT / "Sources/CozyQuickNoteDesk/Models/CatSheet.swift").write_text(SWIFT)
    names, failed = list(COLOURS) + ["bow"], 0
    for start in range(0, len(names), 4):
        children = []
        for name in names[start:start + 4]:
            child = os.fork()
            if child == 0:
                sheet(name)
                os._exit(0)
            children.append(child)
        failed += sum(os.waitpid(child, 0)[1] != 0 for child in children)
    sys.exit(f"{failed} sheets failed" if failed else print(f"{len(names)} sheets with {len(POSES)} poses, the house, the step and the bell"))
