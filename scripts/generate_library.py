#!/usr/bin/env python3
"""Paints the fourth look, the "Old library": books up to the ceiling, mahogany, green cloth and brass lights.

Everything stands where it stands in the first room, as in generate_studio.py, which brings most of the tools.

Usage:  python3 scripts/generate_library.py          (after generate_studio.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/library_<name>, small_library.jpg
"""
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import generate_studio as tools
from generate_studio import BOOKS, DESK, FRAMES, H, RES, W, dark, smooth
from studio_lib import book, cluster, pot, put, wood

EXPOSURE = 1.25                                    # RoomStyle.exposure takes it back
tools.LIGHTER = EXPOSURE * 1.3                      # so much dark wood needs a little more
PLAIN = 120                                        # a light that is switched off
BRASS, CLAY = (178, 138, 72, 255), (150, 84, 52)
RED, GREEN, NAVY, TAN = (112, 38, 34), (38, 66, 50), (38, 48, 78), (156, 116, 72)
BROWN, CREAM, PLUM, GOLD = (84, 54, 36), (206, 188, 150), (84, 44, 62), (150, 112, 52)
OLD = [RED, GREEN, NAVY, TAN, BROWN, PLUM, GOLD, BROWN, GREEN, RED]
BAYS = [(418, 804), (818, 1190), (1206, 1580), (1596, 1982)]
POSTS = (392, 804, 1190, 1580, 1982)
SIDES = [(24, 392, 836), (2010, 2380, 818)]        # x0, x1, and where the green panel begins
LAMPS = (208, 610, 1005, 1393, 1789, 2195)


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """As in generate_studio.py: "wall" is full of books, "window" has glass between the bookcases, "open" has no wall."""
    rnd, old = random.Random(5), random.Random(9)
    c = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(c)

    def timber(x0, y0, x1, y1, base, seed, ring=12):
        c.paste(wood(x1 - x0, y1 - y0, seed=seed, base=base, ring=ring).convert("RGBA"), (x0, y0))

    def shadow(x0, y0, x1, y1, strength):
        """Dark at the top, and gone at the bottom."""
        i = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 255))
        i.putalpha(Image.fromarray((np.linspace(strength, 0, y1 - y0)[:, None] * np.ones((1, x1 - x0))).astype("uint8")))
        c.alpha_composite(i, (x0, y0))

    if kind == "wall":
        timber(0, 0, W, DESK, (70, 40, 28), 9, 34)
        for x0, x1 in BAYS:
            d.rectangle((x0, 0, x1, DESK), fill=(30, 17, 12, 255))
            for y0, y1 in ((40, 212), (236, 414), (438, 620), (644, 830), (854, 1040)):
                x = x0 + 6
                while x < x1 - 34:
                    if old.random() < .07 and x < x1 - 120:
                        x += old.randint(14, 40)
                        continue
                    w, h = old.randint(17, 33), old.randint(118, min(164, y1 - y0 - 8))
                    c.alpha_composite(book(w, h, old.choice(OLD), old), (x, y1 - h))
                    x += w + 1
                timber(x0, y1, x1, y1 + 24, (92, 52, 34), y0, 9)
                d.line((x0, y1, x1, y1), fill=(150, 92, 60, 255), width=2)
                shadow(x0, y0, x1, y0 + 50, 90)
    else:
        d.rectangle((0, 0, W, DESK), fill=(hole,) * 3 + (255,))
    if kind != "open":
        for x0, x1, low in SIDES:                                            # the bookcases on both sides
            timber(x0 - 24, 0, x1 + 24, DESK, (70, 40, 28), 9 + x0, 34)
            d.rectangle((x0, 0, x1, DESK), fill=(44, 26, 18, 255))
            c.paste(smooth(x1 - x0, DESK - low, (50, 78, 62), 1.6, 3), (x0, low))
            d.rectangle((x0, low, x1, DESK), outline=(120, 74, 48, 255), width=9)
        for x in POSTS:
            timber(x, 0, x + 26, DESK, (108, 62, 40), x)
            d.line((x + 3, 0, x + 3, DESK), fill=(158, 100, 66, 255), width=2)
            d.line((x + 25, 0, x + 25, DESK), fill=(44, 24, 16, 255), width=3)
    if kind == "window":                                                     # wooden bars between the panes
        for y, thick in ((236, 14), (640, 14), (DESK - 26, 26)):
            for x0, x1 in zip(POSTS, POSTS[1:]):
                timber(x0 + 26, y, x1, y + thick, (108, 62, 40), y)
                d.line((x0 + 26, y, x1, y), fill=(158, 100, 66, 255), width=2)
        for x0, x1 in zip(POSTS, POSTS[1:]):
            middle = (x0 + 26 + x1) // 2
            timber(middle - 5, 0, middle + 5, DESK, (108, 62, 40), middle)
    timber(0, 0, W, 34, (116, 68, 44), 6, 9)                                 # the moulding under the ceiling
    d.line((0, 34, W, 34), fill=(34, 18, 12, 255), width=4)
    if kind == "wall":                                                       # a ladder on its brass rail
        d.rectangle((418, 222, 1982, 230), fill=BRASS)
        d.line((418, 223, 1982, 223), fill=(226, 192, 120, 255), width=2)
        for a, b in ((1826, 1886), (1912, 1972)):
            d.line((a, 214, b, DESK), fill=(60, 32, 20, 255), width=20)
            d.line((a - 3, 214, b - 3, DESK), fill=(150, 94, 60, 255), width=9)
        for y in range(300, DESK, 100):
            x = 1826 + 60 * (y - 214) / (DESK - 214)
            d.line((x, y, x + 86, y), fill=(136, 84, 54, 255), width=13)
    c.paste(wood(W, H - DESK, seed=4, base=(104, 58, 38), ring=40).convert("RGBA"), (0, DESK))
    d.line((0, DESK, W, DESK), fill=(30, 18, 12, 255), width=4)
    shadow(0, DESK + 2, W, DESK + 48, 140)

    def plank(x0, x1, y):
        timber(x0, y, x1, y + 26, (108, 62, 40), y, 9)
        d.line((x0, y, x1, y), fill=(160, 100, 66, 255), width=3)
        shadow(x0, y + 26, x1, y + 60, 110 if kind != "open" else 60)

    def plant(cx, foot, w, h, leaves, size, spread):
        cluster(c, cx, foot - h + 26, leaves, spread, size, "narrow", rnd, tones=("deep", "mid", "mid"))
        put(c, pot(w, h, CLAY, taper=.86), (cx - w // 2, foot - h), shadow=(4, 5, 6, .45))

    def books(x, foot, heights, colours):
        for h, colour in zip(heights, colours):
            w = rnd.randint(18, 28)
            put(c, book(w, h, colour, rnd), (x, foot - h), shadow=(2, 3, 3, .35))
            x += w + 1

    def picture(number, draw):
        """A golden frame. Its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, border = 3, 10
        i = Image.new("RGBA", (round(w + 2 * border) * z, round(h + 2 * border) * z), (150, 110, 56, 255))
        q = ImageDraw.Draw(i)
        q.rectangle((6, 6, i.width - 7, i.height - 7), outline=(204, 164, 96, 255), width=5)
        q.rectangle((border * z, border * z, i.width - border * z - 1, i.height - border * z - 1), fill=(224, 208, 172, 255) if shelf is None else (shelf,) * 3 + (255,))
        if shelf is None:
            draw(q, i.width, i.height)
        i = i.rotate(-angle, Image.BICUBIC, expand=True)
        i = i.resize((round(i.width / z), round(i.height / z)), Image.LANCZOS)
        put(c, i, (round(mx - i.width / 2), round(my - i.height / 2)), shadow=(4, 7, 9, .5))

    def fern(q, w, h):
        q.line((w / 2, h * .86, w / 2, h * .2), fill=(78, 70, 44), width=8)
        for k in range(6):
            y, long = h * (.78 - k * .1), w * (.24 - k * .022)
            for left in (0, long):
                q.ellipse((w / 2 - left, y - long * .3, w / 2 - left + long, y + long * .3), fill=(78, 70, 44))

    def moth(q, w, h):
        for a in (-1, 1):
            wing = lambda points: [(w / 2 + a * w * x, h * y) for x, y in points]
            q.polygon(wing(((0, .40), (.32, .26), (.30, .50), (.10, .56))), fill=(110, 74, 44))
            q.polygon(wing(((0, .50), (.24, .56), (.16, .72))), fill=(146, 104, 62))
        q.line((w / 2, h * .34, w / 2, h * .64), fill=(60, 40, 26), width=9)

    for x0, x1, y in ((24, 392, 456), (24, 392, 797), (2010, 2380, 436), (2010, 2380, 774)):
        plank(x0, x1, y)
    books(34, 456, (142, 120, 148, 112, 134), (RED, GREEN, BROWN, NAVY, GOLD))
    d.ellipse((190, 330, 290, 430), fill=(168, 132, 84, 255))                # an old globe
    for land in (((-34, -20), (-6, -34), (4, -12), (-16, 4)), ((8, 4), (34, -8), (36, 18), (14, 36)), ((-22, 16), (-4, 18), (-10, 40), (-28, 30))):
        d.polygon([(240 + a, 380 + b) for a, b in land], fill=(116, 82, 48, 255))
    d.arc((180, 320, 300, 440), 50, 250, fill=(200, 156, 84, 255), width=6)
    d.rectangle((214, 438, 266, 456), fill=(84, 48, 30, 255))
    books(312, 456, (118, 98, 124), (PLUM, TAN, GREEN))
    picture(0, fern)
    d.ellipse((222, 744, 300, 797), fill=(196, 176, 132, 255))               # a vase
    d.rectangle((246, 700, 276, 770), fill=(196, 176, 132, 255))
    d.ellipse((240, 692, 282, 710), fill=(120, 96, 60, 255))
    plant(352, 797, 52, 46, 10, 36, 22)
    for (x, y, w, h), colour in zip(BOOKS, (RED, CREAM, GREEN, NAVY, GOLD, PLUM, BROWN)):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(3, 4, 4, .4))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    plant(2338, 436, 48, 44, 12, 44, 26)
    d.polygon([(2040, 650), (2085, 628), (2130, 650)], fill=(120, 88, 44, 255))   # the lantern
    d.rectangle((2040, 644, 2130, 773), outline=(120, 88, 44, 255), width=7)
    d.rectangle((2047, 651, 2123, 766), fill=(170, 140, 92, 255))
    d.line((2085, 651, 2085, 766), fill=(120, 88, 44, 255), width=4)
    picture(1, moth)
    plant(2352, 774, 46, 42, 8, 34, 22)
    for x in LAMPS:                                                          # brass lights on short arms
        d.line((x, 0, x, 28), fill=(196, 150, 78, 255), width=6)
        d.rounded_rectangle((x - 66, 24, x + 66, 46), 9, fill=BRASS)
        d.line((x - 58, 29, x + 58, 29), fill=(232, 200, 130, 255), width=3)
        d.rectangle((x - 56, 44, x + 56, 49), fill=(strip,) * 3 + (255,))
    return np.asarray(c.convert("RGB"), np.float32)


def things():
    def tinted(name, colour, out):
        a = np.asarray(Image.open(RES / name).convert("RGBA"), np.float32).copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(colour) * EXPOSURE, 0, 255)
        Image.fromarray(a.astype("uint8"), "RGBA").save(RES / out, optimize=True)

    for name, colour in {"notebook": (.42, .62, .52), "mug": (.50, .62, .60), "books": (.80, .62, .50), "plant": (.92, .92, .88),
                         "clock": (.88, .80, .68), "pencils": (.86, .82, .74), "pen": (1, 1, 1), "remote": (.86, .84, .80)}.items():
        tinted(f"item_{name}.png", colour, f"library_item_{name}.png")
    for name in ("cat_house", "cat_step", "cat_ledge"):
        tinted(f"{name}.png", (.74, .62, .54), f"library_{name}.png")


if __name__ == "__main__":
    tools.rooms("library_", H, paint)
    # Each light reaches down over its books; the desk gets the light that is left.
    tools.light("library_", paint, lines=[(x - 56, x + 56, 50, 1, 430, .95) for x in LAMPS] + [(0, W, DESK, 1, 360, .55)])
    things()
    tools.small_picture("library", "library_", (.46, .42, .40), reach=(.66, .47, .25), frame=lambda grey: grey * np.array((.62, .42, .30)), cork=(.86, .76, .64))
    print("done")
