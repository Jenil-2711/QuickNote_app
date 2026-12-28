#!/usr/bin/env python3
"""Paints the fifth look, the "Night train": polished wood, brass, red curtains, and the land outside.

Everything stands where it stands in the first room, as in generate_studio.py, which brings most of the tools.

Usage:  python3 scripts/generate_train.py          (after generate_studio.py and generate_views.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/train_<name>, small_train.jpg
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import generate_studio as tools
from generate_studio import BOOKS, DESK, FRAMES, H, RES, W
from studio_lib import book, cluster, pot, put, wood

EXPOSURE = 1.25                                    # RoomStyle.exposure takes it back
tools.LIGHTER = EXPOSURE * 1.12
PLAIN = 130                                        # a light that is switched off
BRASS, POT = (190, 150, 84, 255), (186, 146, 82)
RED, CREAM, TEAL, TAN = (116, 34, 40), (212, 198, 166), (50, 74, 82), (150, 108, 60)
GLASS = (452, 114, 1948, 1090)
LAMPS = (208, 2195)


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """As in generate_studio.py, but the window is always there: "wall" is the same one with its blind down."""
    rnd = random.Random(5)
    c = wood(W, H, seed=17, base=(142, 84, 52), ring=46).convert("RGBA")
    d = ImageDraw.Draw(c)

    def shadow(box, strength, blur, down):
        i = Image.new("RGBA", c.size)
        ImageDraw.Draw(i).rectangle((box[0], box[1] + down, box[2], box[3] + down), fill=(0, 0, 0, strength))
        c.alpha_composite(i.filter(ImageFilter.GaussianBlur(blur)))

    for box in ((24, 96, 392, 440), (24, 500, 392, 780), (24, 836, 392, DESK - 10), (2010, 96, 2380, 420), (2010, 480, 2380, 756), (2010, 816, 2380, DESK - 10)):
        d.rounded_rectangle(box, 14, outline=(96, 54, 34, 255), width=5)     # panels in the wood
        d.rounded_rectangle((box[0] + 4, box[1] + 4, box[2] - 4, box[3] - 4), 12, outline=(184, 122, 80, 255), width=2)
    shadow((424, 86, 1976, 1118), 150, 24, 8)
    d.rounded_rectangle((424, 86, 1976, 1118), 84, fill=BRASS)
    d.rounded_rectangle((428, 90, 1972, 1114), 80, outline=(230, 196, 126, 255), width=3)
    d.rounded_rectangle((436, 98, 1964, 1106), 74, fill=(58, 38, 28, 255))
    if kind == "wall":                                                       # the blind, in soft folds
        w, h = GLASS[2] - GLASS[0], GLASS[3] - GLASS[1]
        y = np.arange(h)
        fold = .90 + .10 * np.sin(y / 34 * 2 * math.pi) - .16 * (y % 34 < 2)
        a = np.array((172, 146, 108), np.float32)[None, None] * fold[:, None, None] * np.ones((1, w, 1))
        a[:40] *= np.linspace(.55, 1, 40)[:, None, None]
        blind = Image.fromarray(a.astype("uint8")).convert("RGBA")
        shape = Image.new("L", (w, h), 0)
        ImageDraw.Draw(shape).rounded_rectangle((0, 0, w - 1, h - 1), 62, fill=255)
        c.paste(blind, GLASS[:2], shape)
        d.rectangle((GLASS[0] + 40, 1052, GLASS[2] - 40, 1064), fill=BRASS)
        for x in (820, 1580):
            d.line((x, 1064, x, 1080), fill=BRASS, width=4)
    else:
        d.rounded_rectangle(GLASS, 62, fill=(hole,) * 3 + (255,))
        for bar in ((1191, 114, 1209, 1090), (452, 300, 1948, 312)):
            d.rectangle(bar, fill=BRASS)
            d.line((bar[0] + 2, bar[1] + 2, bar[0] + 2, bar[3]) if bar[0] == 1191 else (bar[0], bar[1] + 2, bar[2], bar[1] + 2), fill=(230, 196, 126, 255), width=3)
    # the ceiling, curved, and the light behind its edge
    curve = np.linspace(0, 1, 66)[:, None, None] ** 2
    a = (np.array((206, 190, 164)) - curve * np.array((66, 70, 74))) * np.ones((1, W, 1))
    c.paste(Image.fromarray(a.astype("uint8")).convert("RGBA"), (0, 0))
    d.rectangle((0, 64, W, 76), fill=BRASS)
    d.rectangle((0, 76, W, 79), fill=(strip,) * 3 + (255,))
    for x0 in (404, 1880):                                                   # curtains, held by a band
        w = 118
        folds = 1 + .34 * np.cos(np.linspace(0, 1, w) * 10 * math.pi)
        a = np.array(RED)[None, None] * folds[None, :, None] * np.linspace(1.08, .84, DESK - 102)[:, None, None]
        shadow((x0, 98, x0 + w, DESK - 18), 120, 12, 0)
        c.paste(Image.fromarray(np.clip(a, 0, 255).astype("uint8")).convert("RGBA"), (x0, 92))
        d.rounded_rectangle((x0 - 4, 690, x0 + w + 4, 712), 8, fill=BRASS)
    d.rectangle((396, 88, 2004, 97), fill=BRASS)
    d.line((396, 89, 2004, 89), fill=(230, 196, 126, 255), width=2)
    c.paste(wood(W, H - DESK, seed=11, base=(118, 66, 42), ring=40).convert("RGBA"), (0, DESK))
    d.line((0, DESK, W, DESK), fill=(36, 20, 14, 255), width=4)
    d.rectangle((0, DESK + 6, W, DESK + 12), fill=BRASS)

    def rack(x0, x1, y):
        shadow((x0, y, x1, y + 20), 110, 14, 14)
        c.paste(wood(x1 - x0, 20, seed=y, base=(112, 64, 40), ring=9).convert("RGBA"), (x0, y))
        d.line((x0, y - 30, x1, y - 30), fill=BRASS, width=5)
        for x in (x0 + 3, x1 - 4):
            d.line((x, y - 30, x, y), fill=BRASS, width=4)

    def plant(cx, foot, w, h, leaves, size, spread):
        cluster(c, cx, foot - h + 26, leaves, spread, size, "narrow", rnd, tones=("deep", "mid", "mid"))
        put(c, pot(w, h, POT, taper=.86), (cx - w // 2, foot - h), shadow=(4, 5, 6, .45))

    def case(x, foot, w, h, colour):
        """A suitcase with two straps, a handle and a label."""
        shade = lambda v: tuple(int(p * v) for p in colour) + (255,)
        d.arc((x + w * .38, foot - h - 22, x + w * .62, foot - h + 18), 180, 360, fill=shade(.55), width=7)
        d.rounded_rectangle((x, foot - h, x + w, foot), 10, fill=shade(1), outline=shade(.6), width=4)
        for part in (.24, .76):
            d.rectangle((x + w * part - 7, foot - h, x + w * part + 7, foot), fill=shade(.68))
        d.rounded_rectangle((x + w * .4, foot - h * .6, x + w * .6, foot - h * .34), 4, fill=CREAM + (255,))

    def picture(number, draw):
        """A brass frame. Its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, border = 3, 10
        i = Image.new("RGBA", (round(w + 2 * border) * z, round(h + 2 * border) * z), BRASS)
        q = ImageDraw.Draw(i)
        q.rectangle((6, 6, i.width - 7, i.height - 7), outline=(226, 192, 122, 255), width=5)
        q.rectangle((border * z, border * z, i.width - border * z - 1, i.height - border * z - 1), fill=(222, 210, 182, 255) if shelf is None else (shelf,) * 3 + (255,))
        if shelf is None:
            draw(q, i.width, i.height)
        i = i.rotate(-angle, Image.BICUBIC, expand=True)
        i = i.resize((round(i.width / z), round(i.height / z)), Image.LANCZOS)
        put(c, i, (round(mx - i.width / 2), round(my - i.height / 2)), shadow=(4, 7, 9, .5))

    def mountain(q, w, h):
        part = lambda points: [(w * x, h * y) for x, y in points]
        q.polygon(part(((.12, .74), (.40, .36), (.58, .60), (.68, .48), (.88, .74))), fill=(70, 92, 104))
        q.polygon(part(((.33, .455), (.40, .36), (.47, .455))), fill=(240, 240, 236))
        q.ellipse((w * .64, h * .20, w * .80, h * .20 + w * .16), fill=(214, 140, 84))
        q.rectangle((w * .12, h * .74, w * .88, h * .80), fill=(112, 64, 40))

    def ticket(q, w, h):
        q.rounded_rectangle((w * .18, h * .34, w * .82, h * .62), 14, fill=(206, 166, 92))
        q.line((w * .62, h * .36, w * .62, h * .60), fill=(120, 84, 44), width=6)
        for y in (.42, .48, .54):
            q.line((w * .25, h * y, w * .55, h * y), fill=(120, 84, 44), width=7)

    for x0, x1, y in ((24, 392, 456), (24, 392, 797), (2010, 2380, 436), (2010, 2380, 774)):
        rack(x0, x1, y)
    case(40, 456, 190, 112, (128, 76, 44))
    case(244, 456, 130, 86, (62, 84, 90))
    picture(0, mountain)
    d.rounded_rectangle((250, 734, 276, 748), 3, fill=(120, 30, 34, 255))    # a tin
    d.rounded_rectangle((224, 742, 300, 797), 6, fill=(150, 40, 44, 255))
    d.rectangle((224, 756, 300, 762), fill=(214, 174, 96, 255))
    plant(352, 797, 48, 44, 9, 34, 20)
    for (x, y, w, h), colour in zip(BOOKS, (RED, CREAM, TEAL, TAN, (70, 44, 32), (38, 48, 70), (110, 70, 48))):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(3, 4, 4, .4))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    plant(2338, 436, 44, 42, 11, 40, 24)
    d.polygon([(2040, 650), (2085, 628), (2130, 650)], fill=BRASS)           # the lantern
    d.rectangle((2040, 644, 2130, 773), outline=BRASS, width=7)
    d.rectangle((2047, 651, 2123, 766), fill=(170, 146, 104, 255))
    d.line((2085, 651, 2085, 766), fill=BRASS, width=4)
    picture(1, ticket)
    plant(2352, 774, 44, 40, 8, 32, 20)
    for x in LAMPS:                                                          # the lamps on the wall
        d.rectangle((x - 6, 136, x + 6, 166), fill=BRASS)
        d.ellipse((x - 12, 156, x + 12, 176), fill=BRASS)
        d.pieslice((x - 36, 100, x + 36, 180), 180, 360, fill=(strip,) * 3 + (255,))
        d.arc((x - 36, 100, x + 36, 180), 180, 360, fill=BRASS, width=4)
    return np.asarray(c.convert("RGB"), np.float32)


def things():
    def tinted(name, colour, out):
        a = np.asarray(Image.open(RES / name).convert("RGBA"), np.float32).copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(colour) * EXPOSURE, 0, 255)
        Image.fromarray(a.astype("uint8"), "RGBA").save(RES / out, optimize=True)

    for name, colour in {"notebook": (.58, .40, .42), "mug": (.86, .80, .72), "books": (.80, .60, .50), "plant": (.92, .92, .88),
                         "clock": (.90, .82, .68), "pencils": (.86, .82, .74), "pen": (1, 1, 1), "remote": (.86, .84, .80)}.items():
        tinted(f"item_{name}.png", colour, f"train_item_{name}.png")
    for name in ("cat_house", "cat_step", "cat_ledge"):
        tinted(f"{name}.png", (.80, .68, .58), f"train_{name}.png")


if __name__ == "__main__":
    tools.rooms("train_", H, paint)
    lamps = [line for x in LAMPS for line in ((x - 30, x + 30, 150, 1, 420, .95), (x - 30, x + 30, 150, -1, 160, .7))]
    tools.light("train_", paint, lines=lamps + [(0, W, 78, 1, 170, .55), (0, W, DESK, 1, 360, .55)])
    things()
    tools.small_picture("train", "train_", (.40, .38, .42), reach=(.62, .45, .25), behind="view_hills_night",
                        frame=lambda grey: grey * np.array((.70, .50, .36)), cork=(.86, .76, .64))
    print("done")
