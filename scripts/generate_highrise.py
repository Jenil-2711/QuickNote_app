#!/usr/bin/env python3
"""Paints the third look, the "High-rise": steel, pale stone, and a whole city far below.

Everything stands where it stands in the first room, as in generate_studio.py, which brings most of the tools.

Usage:  python3 scripts/generate_highrise.py          (after generate_studio.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/highrise_<name>, small_highrise.jpg
        view_skyline_day.jpg, _sunset.jpg, _night.jpg   the view, for every room
"""
import math
import random
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import generate_studio as tools
from generate_studio import BOOKS, DESK, FRAMES, H, RES, W, dark, smooth
from studio_lib import book, cluster, noise, pot, put

tools.LIGHTER = 1.25                               # RoomStyle.exposure takes it back
PLAIN = 110                                        # a strip that is switched off
STEEL, ROD, CLAY = (92, 96, 102, 255), (120, 124, 130, 255), (196, 196, 194)
HORIZON = 470


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """As in generate_studio.py: "wall" is concrete, "window" is glass, "open" has no wall at all."""
    rnd = random.Random(5)
    c = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(c)

    def steel(x0, y0, x1, y1):
        d.rectangle((x0, y0, x1, y1), fill=STEEL)
        if x1 - x0 < y1 - y0:
            light, shade = (x0 + 2, y0, x0 + 2, y1), (x1 - 1, y0, x1 - 1, y1)
        else:
            light, shade = (x0, y0 + 2, x1, y0 + 2), (x0, y1 - 1, x1, y1 - 1)
        d.line(light, fill=(150, 154, 160, 255), width=3)
        d.line(shade, fill=(44, 46, 50, 255), width=3)

    def concrete(w, h):
        cloud = noise(w, h, 90, 70, 6)
        cloud = (cloud - cloud.mean()) / cloud.std() * 4
        a = np.asarray(smooth(w, h, (150, 150, 150), 1.6, 12), np.float32).copy()
        a[..., :3] += cloud[..., None]
        return Image.fromarray(np.clip(a, 0, 255).astype("uint8"), "RGBA")

    if kind == "wall":
        c.paste(concrete(W, DESK), (0, 0))
        for x in (398, 1192, 1986):                                          # joints between the panels
            d.line((x, 0, x, DESK), fill=(108, 108, 108, 255), width=4)
            d.line((x + 4, 0, x + 4, DESK), fill=(172, 172, 172, 255), width=2)
            for y in (140, 560, 980):
                for side in (-60, 64):
                    d.ellipse((x + side - 7, y - 7, x + side + 7, y + 7), fill=(112, 112, 112, 255))
    else:
        d.rectangle((0, 0, W, DESK), fill=(hole,) * 3 + (255,))
        if kind == "window":
            for x in (0, 398, 798, 1192, 1586, 1986, W - 16):
                steel(x, 0, x + 16, DESK)
            steel(0, 330, W, 356)
            steel(0, DESK - 20, W, DESK)
            c.paste(concrete(404, DESK - 842), (0, 842))
            d.rectangle((0, 836, 404, 846), fill=STEEL)
            for x, y in ((40, 872), (364, 872), (40, 1130), (364, 1130)):
                d.ellipse((x - 5, y - 5, x + 5, y + 5), fill=(104, 104, 104, 255))
    d.rectangle((0, 0, W, 64), fill=(126, 128, 132, 255))                    # the ceiling
    d.rectangle((0, 64, W, 74), fill=(56, 58, 62, 255))
    d.rectangle((0, 67, W, 71), fill=(strip,) * 3 + (255,))
    # the desk: pale stone with a steel edge
    vein = noise(W, H - DESK, 300, 40, 4)
    vein = np.exp(-((vein - np.median(vein)) / (vein.std() * .05)) ** 2) * .07
    stone = np.asarray(smooth(W, H - DESK, (176, 174, 170), 1.2, 21).convert("RGB"), np.float32) * (1 - vein[..., None])
    c.paste(Image.fromarray(stone.astype("uint8")).convert("RGBA"), (0, DESK))
    d.rectangle((0, DESK - 1, W, DESK + 8), fill=(70, 72, 76, 255))
    d.rectangle((0, DESK - 7, W, DESK - 4), fill=(strip,) * 3 + (255,))
    edge = Image.new("RGBA", (W, 60), (0, 0, 0, 255))
    edge.putalpha(Image.fromarray((np.linspace(110, 0, 60)[:, None] * np.ones((1, W))).astype("uint8")))
    c.alpha_composite(edge, (0, DESK + 8))

    def plank(x0, x1, y):
        for x in (x0 + 26, x1 - 32):                                         # it hangs on thin rods
            d.rectangle((x, 0 if y < 500 else y - 330, x + 5, y), fill=ROD)
        d.rectangle((x0, y, x1, y + 16), fill=(104, 108, 114, 255))
        d.line((x0, y, x1, y), fill=(170, 174, 180, 255), width=2)
        d.rectangle((x0 + 10, y + 15, x1 - 10, y + 18), fill=(strip,) * 3 + (255,))

    def plant(cx, foot, w, h, leaves, size, spread):
        cluster(c, cx, foot - h + 26, leaves, spread, size, "narrow", rnd, tones=("deep", "mid", "mid"))
        put(c, pot(w, h, CLAY, taper=.9), (cx - w // 2, foot - h), shadow=(4, 5, 6, .4))

    def picture(number):
        """A steel frame with a drawing; its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, border = 3, 8
        i = Image.new("RGBA", (round(w + 2 * border) * z, round(h + 2 * border) * z), (168, 172, 178, 255))
        q = ImageDraw.Draw(i)
        area = (border * z, border * z, i.width - border * z - 1, i.height - border * z - 1)
        q.rectangle(area, fill=(240, 238, 232, 255) if shelf is None else (shelf,) * 3 + (255,))
        cx, cy, ground = i.width / 2, i.height / 2, i.height - 150
        if shelf is None and number == 0:                                    # a skyline in one line
            own, x, points = random.Random(2), 60, [(60, ground)]
            while x < i.width - 70:
                high, wide = own.choice((90, 150, 220, 280, 130)), own.choice((24, 34, 44))
                points += [(x, ground - high), (x + wide, ground - high)]
                x += wide
            q.line(points + [(x, ground)], fill=(70, 72, 78, 255), width=6, joint="curve")
            q.line((40, ground, i.width - 40, ground), fill=(70, 72, 78, 255), width=6)
        elif shelf is None:
            for r in range(5):
                n = 40 + r * 26
                q.arc((cx - n, cy - n, cx + n, cy + n), 200 - r * 8, 340 + r * 8, fill=(196, 120, 84, 255), width=9)
        i = i.rotate(-angle, Image.BICUBIC, expand=True)
        i = i.resize((round(i.width / z), round(i.height / z)), Image.LANCZOS)
        put(c, i, (round(mx - i.width / 2), round(my - i.height / 2)), shadow=(4, 6, 8, .45))

    for x0, x1, y in ((24, 392, 456), (24, 392, 797), (2010, 2380, 436), (2010, 2380, 774)):
        plank(x0, x1, y)
    plant(104, 456, 90, 76, 16, 64, 40)
    for x, w, h, k in ((196, 30, 120, 1), (230, 26, 164, .9), (260, 34, 96, 1.05), (298, 24, 136, .95), (326, 34, 70, 1)):   # a model of towers
        shade = lambda v: tuple(int(p * k * v) for p in (206, 204, 198)) + (255,)
        d.rectangle((x, 456 - h, x + w, 456), fill=shade(1))
        d.rectangle((x + int(w * .68), 456 - h, x + w, 456), fill=shade(.8))
        for y in range(466 - h, 452, 11):
            d.line((x + 4, y, x + w - 4, y), fill=shade(.88))
    d.rectangle((186, 450, 372, 457), fill=(120, 92, 64, 255))
    picture(0)
    plant(352, 797, 50, 46, 10, 36, 22)
    d.ellipse((222, 706, 302, 786), fill=(150, 170, 186, 255))               # a globe
    for land in (((-26, -18), (-8, -28), (2, -16), (-8, 0), (-20, -2)), ((4, 2), (20, -6), (28, 8), (14, 26), (4, 18)), ((-14, 10), (-4, 14), (-8, 28), (-16, 24))):
        d.polygon([(262 + a, 746 + b) for a, b in land], fill=(196, 190, 160, 255))
    d.arc((214, 698, 310, 794), 60, 240, fill=(190, 160, 104, 255), width=5)
    d.rectangle((244, 790, 280, 797), fill=(120, 92, 64, 255))
    colours = ((60, 72, 88), (222, 218, 208), (112, 118, 124), (156, 104, 76), (84, 96, 108), (52, 56, 62), (128, 108, 86))
    for (x, y, w, h), colour in zip(BOOKS, colours):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(3, 4, 4, .35))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    plant(2338, 436, 48, 46, 12, 44, 26)
    d.rectangle((2040, 644, 2130, 773), outline=ROD, width=6)                # the lantern
    d.rectangle((2047, 651, 2123, 766), fill=(170, 154, 126, 255))
    d.line((2085, 651, 2085, 766), fill=ROD, width=4)
    picture(1)
    plant(2352, 774, 46, 42, 9, 34, 22)
    return np.asarray(c.convert("RGB"), np.float32)


def things():
    looks = {"mug": (.8, 0), "pencils": (.8, .25), "books": (.76, .18), "notebook": (.64, .12), "clock": (.8, .3), "pen": (1.12, .1), "remote": (.8, 1), "plant": (.8, 1)}
    for name, (shade, colour) in looks.items():
        dark(Image.open(RES / f"item_{name}.png"), shade, colour).save(RES / f"highrise_item_{name}.png", optimize=True)
    for name in ("cat_house", "cat_step", "cat_ledge"):
        dark(Image.open(RES / f"{name}.png"), .8, .25).save(RES / f"highrise_{name}.png", optimize=True)


# ------------------------------------------------------------ the view from up here
SKY = {"day": ((108, 156, 204), (214, 228, 236)), "sunset": ((74, 98, 140), (250, 168, 96)), "night": ((10, 14, 30), (44, 46, 66))}
HAZE = {"day": (190, 206, 218), "sunset": (212, 140, 104), "night": (40, 40, 58)}
NEAR = {"day": (122, 130, 138), "sunset": (58, 52, 70), "night": (13, 15, 26)}
CLOUDS = {"day": (248, 250, 252), "sunset": (255, 196, 140), "night": (58, 58, 78)}
LIT = {"day": 0, "sunset": .12, "night": .42}
STREETS = {"day": 0, "sunset": .04, "night": .26}


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def whole(colour):
    return tuple(int(min(255, v)) for v in colour)


def view(hour):
    """A city that does not exist, with the haze of distance."""
    stars, rnd = np.random.RandomState(3), random.Random(7)
    haze, near, lit = HAZE[hour], NEAR[hour], LIT[hour]
    top, low = (np.array(v, np.float32) for v in SKY[hour])
    down = np.linspace(0, 1, HORIZON)[:, None, None]
    a = np.zeros((DESK, W, 3), np.float32)
    sky = top + (low - top) * down ** 1.35
    n = sum(noise(W, HORIZON, sx, sy, seed) * k for sx, sy, seed, k in ((420, 46, 5, .55), (170, 22, 8, .3), (60, 10, 11, .15)))
    n = (n - n.min()) / (n.max() - n.min())
    cloud = np.clip((n - .52) * 3.2, 0, 1)[..., None] * (.25 + .75 * down) * .6
    a[:HORIZON] = sky * (1 - cloud) + np.array(CLOUDS[hour]) * cloud
    if hour == "sunset":
        yy, xx = np.mgrid[0:HORIZON, 0:W]
        for wide, high, up, colour in ((520, 150, 20, (60, 46, 10)), (70, 52, 34, (60, 90, 90))):
            a[:HORIZON] += np.exp(-(((xx - 1500) / wide) ** 2 + ((yy - HORIZON + up) / high) ** 2))[..., None] * np.array(colour)
    image = Image.fromarray(np.clip(a, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(image)
    if hour == "night":
        for _ in range(170):
            v = int(stars.uniform(70, 170))
            d.point((stars.uniform(0, W), stars.uniform(0, HORIZON * .62)), fill=(v, v, v + 10))
    d.rectangle((0, HORIZON, W, DESK), fill=whole(mix(haze, near, .3)))
    water = whole(mix(haze, SKY[hour][1], .62))
    for shore in ([(0, 3), (700, 2), (980, 16), (620, 30), (0, 22)], [(1650, 2), (W, 2), (W, 34), (2050, 30), (1760, 14)]):
        d.polygon([(x, HORIZON + y) for x, y in shore], fill=water)

    def tower(x, foot, w, h, far, lit):
        k = rnd.uniform(.84, 1.16)
        body = tuple(v * k for v in mix(near, haze, far))
        y = foot - h
        d.rectangle((x, y, x + w, foot), fill=whole(body))
        d.rectangle((x + w - max(1, w * .28), y, x + w, foot), fill=whole(v * (1.14 if hour == "sunset" else .80) for v in body))
        if w > 9:
            d.rectangle((x, y, x + w, y + max(1, w * .06)), fill=whole(v * 1.22 + 4 for v in body))
        step = max(3, w * .13) if w > 20 else 3
        pane = max(1, step * .42)
        for wy in np.arange(y + step, foot - 1, step * 1.25):
            for wx in np.arange(x + step * .6, x + w - step * .5, step):
                r = rnd.random()
                if r < lit:
                    lamp = rnd.choice(((255, 214, 140), (255, 190, 104), (238, 236, 220), (255, 226, 176)))
                    d.rectangle((wx, wy, wx + pane - .5, wy + pane * 1.1 - .5), fill=whole(mix(body, lamp, rnd.uniform(.5, 1) * (1 - .28 * far))))
                elif hour == "day" and r < .6 and w > 14:
                    d.rectangle((wx, wy, wx + pane - .5, wy + pane - .5), fill=whole(v * .84 for v in body))

    y, has_skyline = HORIZON + 8.0, False
    while y < DESK + 190:                          # rows of houses, from the horizon to right below the window
        part = (y - HORIZON) / (DESK - HORIZON)
        size, far = 4 + 92 * part ** 1.25, max(0, 1 - part * 1.7) ** 1.4
        if part > .05:
            high = max(1, size * .10)
            d.rectangle((0, y - 2 * high, W, y - high), fill=whole(mix(mix(near, (255, 170, 90), STREETS[hour]), haze, far)))
        x = -rnd.uniform(0, size)
        while x < W:
            w = size * rnd.uniform(.55, 1.25)
            tower(x, y, w, size * rnd.choice((.45, .6, .8, .8, 1.0, 1.3, 1.7)) * (1 if part < .62 else .82), far, lit)
            x += w + size * rnd.uniform(.04, .24)
        y += max(5, size * .62)
        if y > HORIZON + 22 and not has_skyline:
            has_skyline = True
            for _ in range(120):
                x = rnd.choice((760, 1190, 1190, 1640)) + rnd.gauss(0, 150)
                tall = .55 + .45 * math.exp(-((x - 1190) / 330) ** 2)
                tower(x, HORIZON + 36, rnd.uniform(18, 38), rnd.uniform(40, 170) * tall + 24, rnd.uniform(.40, .66), lit)
            for x, w, h in ((1262, 46, 262), (1010, 40, 206), (1452, 38, 190), (832, 34, 150), (1660, 40, 158)):
                tower(x, HORIZON + 38, w, h, .45, lit * 1.1)
            tower(1270, HORIZON - 210, 30, 34, .42, lit)
            d.polygon([(1278, HORIZON - 242), (1292, HORIZON - 242), (1285, HORIZON - 350)], fill=whole(mix(near, haze, .42)))
    if hour != "day":                              # one avenue that runs to the horizon
        cars = Image.new("RGB", image.size)
        e = ImageDraw.Draw(cars)
        for k in range(150):
            part = (k / 150) ** 1.6
            for side, colour in ((-1, (255, 232, 190)), (1, (255, 70, 44))):
                x, cy, r = 1760 + 165 * part ** 1.1 + side * (3 + 22 * part), HORIZON + 26 + (DESK - HORIZON) * part, 1 + 4 * part
                e.ellipse((x - r, cy - r, x + r, cy + r), fill=colour)
        a = np.asarray(image, np.float32) + np.asarray(cars.filter(ImageFilter.GaussianBlur(3)), np.float32) * (.42 if hour == "night" else .16)
        image = Image.fromarray(np.clip(a, 0, 255).astype("uint8"))
        a = a + np.asarray(image.filter(ImageFilter.GaussianBlur(16)), np.float32) * (.62 if hour == "night" else .06)
        image = Image.fromarray(np.clip(a, 0, 255).astype("uint8"))
    mist = np.zeros((DESK, 1, 1), np.float32)
    mist[HORIZON - 60:HORIZON + 150] = np.concatenate([np.linspace(0, .55, 75), np.linspace(.55, 0, 135)])[:, None, None]
    a = np.asarray(image, np.float32) * (1 - mist) + np.array(haze) * mist
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(RES / f"view_skyline_{hour}.jpg", quality=84)


if __name__ == "__main__":
    with ProcessPoolExecutor(3) as pool:
        views = [pool.submit(view, hour) for hour in SKY]
        tools.rooms("highrise_", H, paint)
        tools.light("highrise_", paint, ceiling=72, shelves=((24, 392, 474), (24, 392, 815), (2010, 2380, 454), (2010, 2380, 792)))
        things()
        for job in views:
            job.result()
    tools.small_picture("highrise", "highrise_", (.70, .56, .52), reach=(.36, .27, .17), behind="view_skyline_sunset", frame=lambda grey: grey * .5 + .36, cork=(.92, .80, .72))
    print("done")
