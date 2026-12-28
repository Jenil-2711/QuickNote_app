#!/usr/bin/env python3
"""Paints the sixth look, the "Attic": sloping beams, a small round window, and a string of lights below the roof.

Everything stands where it stands in the first room, as in generate_studio.py, which brings most of the tools.

Usage:  python3 scripts/generate_attic.py          (after generate_studio.py and generate_views.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/attic_<name>, small_attic.jpg
"""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import generate_studio as tools
from generate_studio import BOOKS, DESK, FRAMES, H, RES, W
from studio_lib import book, cluster, pot, put, wood

EXPOSURE = 1.25                                    # RoomStyle.exposure takes it back
tools.LIGHTER = EXPOSURE
PLAIN = 150                                        # a light that is switched off
BEAM, CLAY = (98, 62, 40), (180, 104, 70)
TAN, CREAM, RED, BROWN = (156, 116, 72), (206, 188, 150), (112, 38, 34), (84, 54, 36)
NAVY, GREEN = (38, 48, 78), (38, 66, 50)
X, Y, R = 1200, 268, 206                           # the round window


def bulbs():
    """Along both slopes of the roof, and across its flat middle."""
    points = []
    for a, b in (((-10, 372), (796, 26)), ((830, 26), (1570, 26)), ((1604, 26), (2410, 372))):
        for k in range(24):
            t = k / 23
            points.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + 14 + 20 * math.sin(t * math.pi * 4) ** 2 * (a[1] != b[1])))
    return points


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """As in generate_studio.py: "wall" has closed shutters, "window" the view, "open" only the roof and the posts."""
    rnd = random.Random(5)
    c = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(c)

    def timber(w, h, base, seed, plank=None, ring=12):
        return wood(w, h, seed=seed, base=base, plank=plank, ring=ring).convert("RGBA")

    def shadow(box, strength, blur, right, down):
        i = Image.new("RGBA", c.size)
        ImageDraw.Draw(i).rectangle((box[0] + right, box[1] + down, box[2] + right, box[3] + down), fill=(0, 0, 0, strength))
        c.alpha_composite(i.filter(ImageFilter.GaussianBlur(blur)))

    def disc(image):
        shape = Image.new("L", image.size, 0)
        ImageDraw.Draw(shape).ellipse((0, 0, image.width - 1, image.height - 1), fill=255)
        image.putalpha(shape)
        return image

    if kind == "open":
        d.rectangle((0, 0, W, DESK), fill=(hole,) * 3 + (255,))
    else:
        c.paste(timber(W, DESK, (176, 132, 92), 12, 96, 30), (0, 0))
        shadow((X - R, Y - R, X + R, Y + R), 90, 26, 0, 16)
        edge = R + 36
        c.alpha_composite(disc(timber(2 * edge, 2 * edge, (112, 72, 46), 8, None, 16)), (X - edge, Y - edge))
        if kind == "window":
            d.ellipse((X - R, Y - R, X + R, Y + R), fill=(hole,) * 3 + (255,))
            for bar in ((X - 9, Y - R, X + 9, Y + R), (X - R, Y - 9, X + R, Y + 9)):
                d.rectangle(bar, fill=(112, 72, 46, 255))
                d.line((bar[0] + 1, bar[1] + 1, bar[0] + 1, bar[3]) if bar[0] == X - 9 else (bar[0], bar[1] + 1, bar[2], bar[1] + 1), fill=(160, 112, 76, 255), width=2)
        else:                                                                # two shutters with small knobs
            shutters = timber(2 * R, 2 * R, (138, 94, 62), 19, 58, 12).rotate(90)
            c.alpha_composite(disc(shutters), (X - R, Y - R))
            d.line((X, Y - R, X, Y + R), fill=(52, 32, 20, 255), width=6)
            for side in (-1, 1):
                for y in (Y - 110, Y + 96):
                    x0, x1 = sorted((X + side * 14, X + side * 158))
                    d.rectangle((x0, y, x1, y + 20), fill=(112, 72, 46, 255), outline=(74, 46, 28, 255), width=2)
                d.ellipse((X + side * 24 - 8, Y - 8, X + side * 24 + 8, Y + 8), fill=(178, 138, 72, 255))
    for side in (0, 1):                                                      # the roof on both sides, each with its beam
        roof = Image.new("RGBA", c.size)
        roof.alpha_composite(timber(1700, 900, (150, 106, 70), 20 + 2 * side, 84, 26).rotate(-23.5 if side else 23.5, Image.BICUBIC, expand=True).crop(
            (0, 560, 900, 1000) if side else (760, 560, 1660, 1000)), (1500, 0) if side else (0, 0))
        shape = Image.new("L", c.size, 0)
        ImageDraw.Draw(shape).polygon([(W, 0), (W - 820, 0), (W, 356)] if side else [(0, 0), (820, 0), (0, 356)], fill=255)
        roof.putalpha(shape)
        backing = Image.new("RGBA", c.size, (150, 106, 70, 255))
        backing.alpha_composite(roof)
        c.paste(backing, (0, 0), shape)
        beam = timber(1000, 46, BEAM, 30 + 2 * side).rotate(-23.5 if side else 23.5, Image.BICUBIC, expand=True)
        x, cut = (W - beam.width + 60, 0) if side else (0, 60)
        beam = beam.crop((cut, 22, beam.width - 60 * side, beam.height))
        shade = Image.new("RGBA", c.size)
        shade.paste((0, 0, 0, 130), (x + 4, 22), beam.getchannel("A"))
        c.alpha_composite(shade.filter(ImageFilter.GaussianBlur(14)))
        c.alpha_composite(beam, (x, 0))
    c.paste(timber(860, 26, BEAM, 34), (770, 0))
    for x in (402, 1960):                                                    # two posts that carry the beams
        shadow((x, 180, x + 38, DESK), 120, 14, 8, 0)
        c.paste(timber(38, DESK - 176, (104, 66, 42), x), (x, 176))
        d.line((x + 3, 180, x + 3, DESK), fill=(160, 112, 76, 255), width=3)
    # the string of lights hangs behind everything that stands on the shelves
    points = bulbs()
    d.line(points, fill=(50, 38, 28, 255), width=3)
    for x, y in points:
        d.rectangle((x - 3, y - 9, x + 3, y - 3), fill=(50, 38, 28, 255))
        d.ellipse((x - 6, y - 5, x + 6, y + 9), fill=(strip,) * 3 + (255,))
    c.paste(timber(W, H - DESK, (142, 96, 62), 4, 112, 40), (0, DESK))
    d.line((0, DESK, W, DESK), fill=(48, 30, 20, 255), width=4)

    def plank(x0, x1, y):
        shadow((x0, y, x1, y + 26), 110, 16, 4, 16)
        c.paste(timber(x1 - x0, 26, (132, 88, 56), y, None, 9), (x0, y))
        d.line((x0, y, x1, y), fill=(176, 122, 80, 255), width=3)
        for x in (x0 + 40, x1 - 52):
            d.polygon([(x, y + 26), (x + 10, y + 26), (x + 10, y + 60), (x, y + 78)], fill=(70, 44, 28, 255))

    def plant(cx, foot, w, h, leaves, size, spread):
        cluster(c, cx, foot - h + 26, leaves, spread, size, "narrow", rnd, tones=("deep", "mid", "mid"))
        put(c, pot(w, h, CLAY, taper=.86), (cx - w // 2, foot - h), shadow=(4, 5, 6, .45))

    def picture(number, draw):
        """A wooden frame. Its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, border = 3, 10
        i = Image.new("RGBA", (round(w + 2 * border) * z, round(h + 2 * border) * z), (120, 80, 50, 255))
        q = ImageDraw.Draw(i)
        q.rectangle((border * z, border * z, i.width - border * z - 1, i.height - border * z - 1), fill=(226, 214, 188, 255) if shelf is None else (shelf,) * 3 + (255,))
        if shelf is None:
            draw(q, i.width, i.height)
        i = i.rotate(-angle, Image.BICUBIC, expand=True)
        i = i.resize((round(i.width / z), round(i.height / z)), Image.LANCZOS)
        put(c, i, (round(mx - i.width / 2), round(my - i.height / 2)), shadow=(4, 7, 9, .5))

    def kite(q, w, h):
        q.polygon([(w * .54, h * .16), (w * .76, h * .34), (w * .50, h * .56), (w * .32, h * .32)], fill=(190, 110, 84))
        q.line((w * .54, h * .16, w * .50, h * .56), fill=(120, 70, 50), width=6)
        q.line((w * .32, h * .32, w * .76, h * .34), fill=(120, 70, 50), width=6)
        tail = [(w * (.50 - .10 * t + .07 * math.sin(t * 9)), h * (.56 + .30 * t)) for t in np.linspace(0, 1, 40)]
        q.line(tail, fill=(110, 130, 150), width=7)
        for x, y in tail[8::9]:
            q.polygon([(x - 20, y - 12), (x, y), (x - 20, y + 12)], fill=(96, 120, 84))
            q.polygon([(x + 20, y - 12), (x, y), (x + 20, y + 12)], fill=(96, 120, 84))

    def boat(q, w, h):
        part = lambda points: [(w * x, h * y) for x, y in points]
        q.polygon(part(((.24, .62), (.76, .62), (.66, .72), (.34, .72))), fill=(120, 72, 46))
        q.polygon(part(((.50, .26), (.50, .60), (.30, .60))), fill=(190, 110, 84))
        q.polygon(part(((.53, .32), (.53, .60), (.70, .60))), fill=(110, 130, 150))
        q.line((w * .16, h * .78, w * .84, h * .78), fill=(110, 130, 150), width=8)

    for x0, x1, y in ((24, 392, 456), (24, 392, 797), (2010, 2380, 436), (2010, 2380, 774)):
        plank(x0, x1, y)
    d.arc((96, 344, 142, 384), 180, 360, fill=(70, 42, 24, 255), width=7)    # an old suitcase
    c.paste(timber(170, 92, (136, 84, 48), 3, None, 40), (34, 364))
    d.rectangle((34, 364, 204, 456), outline=(70, 42, 24, 255), width=5)
    for x in (66, 158):
        d.rectangle((x, 364, x + 14, 456), fill=(84, 52, 30, 255))
    d.rounded_rectangle((224, 372, 334, 456), 12, fill=(164, 134, 142, 255))   # a hat box
    d.rounded_rectangle((218, 360, 340, 388), 8, fill=(136, 104, 114, 255))
    plant(364, 456, 40, 40, 8, 32, 18)
    picture(0, kite)
    d.rounded_rectangle((226, 716, 300, 797), 8, fill=(172, 190, 192, 255))  # a jar of marbles
    for x, y, colour in ((232, 776, RED), (250, 776, (200, 160, 80)), (268, 776, (90, 120, 144)), (240, 760, (100, 130, 100)), (260, 760, (180, 100, 80)), (278, 762, (200, 160, 80))):
        d.ellipse((x, y, x + 16, y + 16), fill=colour + (255,))
    d.rectangle((226, 712, 300, 722), fill=(120, 80, 50, 255))
    plant(352, 797, 50, 46, 10, 36, 22)
    for (x, y, w, h), colour in zip(BOOKS, (TAN, CREAM, RED, BROWN, NAVY, GREEN, (128, 92, 58))):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(3, 4, 4, .4))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    plant(2338, 436, 46, 44, 12, 42, 26)
    d.polygon([(2040, 650), (2085, 628), (2130, 650)], fill=(60, 42, 26, 255))   # the lantern
    d.rectangle((2040, 644, 2130, 773), outline=(60, 42, 26, 255), width=7)
    d.rectangle((2047, 651, 2123, 766), fill=(170, 140, 92, 255))
    d.line((2085, 651, 2085, 766), fill=(60, 42, 26, 255), width=4)
    picture(1, boat)
    plant(2352, 774, 46, 42, 8, 34, 22)
    return np.asarray(c.convert("RGB"), np.float32)


def things():
    def tinted(name, colour, out):
        a = np.asarray(Image.open(RES / name).convert("RGBA"), np.float32).copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(colour) * EXPOSURE, 0, 255)
        Image.fromarray(a.astype("uint8"), "RGBA").save(RES / out, optimize=True)

    for name, colour in {"notebook": (.78, .70, .66), "mug": (.84, .80, .74), "books": (.86, .76, .66), "plant": (.92, .92, .88),
                         "clock": (.90, .84, .74), "pencils": (.86, .82, .74), "pen": (1, 1, 1), "remote": (.86, .84, .80)}.items():
        tinted(f"item_{name}.png", colour, f"attic_item_{name}.png")
    for name in ("cat_house", "cat_step", "cat_ledge"):
        tinted(f"{name}.png", (.80, .74, .68), f"attic_{name}.png")


if __name__ == "__main__":
    tools.rooms("attic_", H, paint)
    tools.light("attic_", paint, lines=[(x, x, y, 0, 240, .27) for x, y in bulbs()[::2]] + [(0, W, DESK, 1, 360, .55), (0, W, DESK, -1, 260, .22)])
    things()
    tools.small_picture("attic", "attic_", (.52, .47, .44), reach=(.58, .42, .23), behind="view_mountains_sunset",
                        frame=lambda grey: grey * np.array((.86, .64, .46)), cork=(.92, .82, .70))
    print("done")
