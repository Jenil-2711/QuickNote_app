#!/usr/bin/env python3
"""Paints the seventh look, the "Café corner": brick, a green window with an awning, and three hanging lamps.

Everything stands where it stands in the first room, as in generate_studio.py, which brings most of the tools.

Usage:  python3 scripts/generate_cafe.py          (after generate_studio.py and generate_views.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/cafe_<name>, small_cafe.jpg
        view_street_day.jpg, _sunset.jpg, _night.jpg   the street outside, for every room
"""
import math
import random
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import generate_studio as tools
from generate_studio import BOOKS, DESK, FRAMES, H, RES, W
from studio_lib import book, cluster, noise, pot, put, wood

EXPOSURE = 1.25                                    # RoomStyle.exposure takes it back
tools.LIGHTER = EXPOSURE
PLAIN = 170                                        # a light that is switched off
GREEN, EDGE, BRASS = (44, 62, 54, 255), (84, 110, 98, 255), (178, 138, 76, 255)
WHITE, ROSE, SAGE, HONEY = (212, 200, 178), (164, 92, 72), (92, 118, 108), (190, 150, 88)
LAMPS = (680, 1200, 1720)


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """As in generate_studio.py: "wall" has the curtain drawn, "window" the street, "open" only shelves and lamps."""
    rnd = random.Random(5)
    c = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    d = ImageDraw.Draw(c)

    def timber(x0, y0, x1, y1, base, seed, plank=None, ring=9):
        c.paste(wood(x1 - x0, y1 - y0, seed=seed, base=base, plank=plank, ring=ring).convert("RGBA"), (x0, y0))

    def shadow(box, strength, blur, down):
        i = Image.new("RGBA", c.size)
        ImageDraw.Draw(i).rectangle((box[0], box[1] + down, box[2], box[3] + down), fill=(0, 0, 0, strength))
        c.alpha_composite(i.filter(ImageFilter.GaussianBlur(blur)))

    def bar(x0, y0, x1, y1):
        d.rectangle((x0, y0, x1, y1), fill=GREEN)
        d.line((x0 + 3, y0, x0 + 3, y1) if y1 - y0 > x1 - x0 else (x0, y0 + 3, x1, y0 + 3), fill=EDGE, width=3)

    if kind == "open":
        d.rectangle((0, 0, W, DESK), fill=(hole,) * 3 + (255,))
    else:
        brick = np.asarray(Image.open(RES / "wall_brick.jpg").convert("RGB").resize((W, DESK)), np.float32)
        grey = brick.mean(-1, keepdims=True)
        c.paste(Image.fromarray(np.clip((grey + (brick - grey) * .85) * .84, 0, 255).astype("uint8")).convert("RGBA"), (0, 0))
        shadow((420, 80, 1980, 1120), 130, 22, 0)
        if kind == "window":
            d.rectangle((440, 100, 1960, 1110), fill=(hole,) * 3 + (255,))
        else:                                                                # linen, in soft folds
            across = np.linspace(0, 1, 1520)
            fold = 1 + .085 * np.sin(across * 44 * math.pi) + .045 * np.sin(across * 17 * math.pi + 1)
            a = np.array((178, 164, 138), np.float32)[None, None] * fold[None, :, None] * np.linspace(.86, 1, 1010)[:, None, None]
            a += noise(1520, 1010, 3, 3, 4)[..., None] * 5
            c.paste(Image.fromarray(np.clip(a, 0, 255).astype("uint8")).convert("RGBA"), (440, 100))
            d.line((1200, 100, 1200, 1110), fill=(110, 98, 80, 255), width=4)
        for box in ((416, 84, 1984, 108), (416, 1106, 1984, DESK), (416, 84, 442, DESK), (1958, 84, 1984, DESK)):
            bar(*box)
        if kind == "window":
            for box in ((930, 84, 948, 1110), (1450, 84, 1468, 1110), (440, 330, 1960, 344)):
                bar(*box)
        for i, x in enumerate(range(416, 1984, 56)):                         # the awning, in quiet colours
            colour = (98, 122, 106, 255) if i % 2 else (204, 192, 168, 255)
            d.rectangle((x, 34, x + 55, 84), fill=colour)
            d.pieslice((x, 60, x + 55, 108), 0, 180, fill=colour)
        shadow((416, 34, 1984, 38), 90, 6, 4)
        d.rectangle((410, 22, 1990, 36), fill=(60, 42, 30, 255))
    timber(0, DESK, W, H, (158, 108, 68), 4, 150, 40)
    d.line((0, DESK, W, DESK), fill=(48, 32, 20, 255), width=4)

    def plank(x0, x1, y):
        shadow((x0, y, x1, y + 26), 110, 16, 16)
        timber(x0, y, x1, y + 26, (122, 80, 50), y)
        d.line((x0, y, x1, y), fill=(166, 114, 74, 255), width=3)
        for x in (x0 + 40, x1 - 52):
            d.polygon([(x, y + 26), (x + 10, y + 26), (x + 10, y + 60), (x, y + 78)], fill=(40, 38, 38, 255))

    def plant(cx, foot, w, h, leaves, size, spread):
        cluster(c, cx, foot - h + 26, leaves, spread, size, "narrow", rnd, tones=("deep", "mid", "mid"))
        put(c, pot(w, h, WHITE, taper=.86), (cx - w // 2, foot - h), shadow=(4, 5, 6, .45))

    def cup(x, foot, colour, w=46, h=36):
        d.arc((x + w - 8, foot - h + 6, x + w + 16, foot - 8), 270, 90, fill=colour + (255,), width=6)
        d.rounded_rectangle((x, foot - h, x + w, foot), 9, fill=colour + (255,))
        d.line((x + 6, foot - h + 2, x + w - 6, foot - h + 2), fill=tuple(int(v * .7) for v in colour) + (255,), width=3)

    def picture(number, draw):
        """A dark frame. Its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, border = 3, 10
        i = Image.new("RGBA", (round(w + 2 * border) * z, round(h + 2 * border) * z), (58, 42, 32, 255))
        q = ImageDraw.Draw(i)
        q.rectangle((border * z, border * z, i.width - border * z - 1, i.height - border * z - 1), fill=(222, 212, 190, 255) if shelf is None else (shelf,) * 3 + (255,))
        if shelf is None:
            draw(q, i.width, i.height)
        i = i.rotate(-angle, Image.BICUBIC, expand=True)
        i = i.resize((round(i.width / z), round(i.height / z)), Image.LANCZOS)
        put(c, i, (round(mx - i.width / 2), round(my - i.height / 2)), shadow=(4, 7, 9, .5))

    def coffee(q, w, h):
        q.arc((w * .60, h * .49, w * .80, h * .65), 270, 90, fill=(110, 68, 44), width=12)
        q.rounded_rectangle((w * .28, h * .46, w * .66, h * .70), 20, fill=(110, 68, 44))
        for x in (.36, .48):
            q.arc((w * x, h * .26, w * (x + .08), h * .36), 90, 270, fill=(150, 110, 80), width=7)
            q.arc((w * x, h * .34, w * (x + .08), h * .44), 270, 90, fill=(150, 110, 80), width=7)

    def cake(q, w, h):
        q.polygon([(w * .22, h * .48), (w * .74, h * .42), (w * .78, h * .60), (w * .24, h * .68)], fill=(210, 164, 110))
        q.polygon([(w * .22, h * .48), (w * .74, h * .42), (w * .50, h * .34)], fill=(244, 234, 220))
        q.ellipse((w * .44, h * .28, w * .56, h * .28 + w * .12), fill=(170, 64, 56))
        q.line((w * .16, h * .72, w * .86, h * .72), fill=SAGE, width=10)

    for x0, x1, y in ((24, 392, 456), (24, 392, 797), (2010, 2380, 436), (2010, 2380, 774)):
        plank(x0, x1, y)
    d.rounded_rectangle((52, 320, 224, 344), 6, fill=(170, 170, 168, 255))   # the coffee machine
    d.rounded_rectangle((40, 336, 236, 456), 12, fill=(150, 64, 52, 255))
    d.rectangle((40, 378, 236, 392), fill=(186, 186, 182, 255))
    for x in (60, 88):
        d.ellipse((x, 350, x + 18, 368), fill=(224, 220, 208, 255), outline=(90, 90, 90, 255))
    d.rectangle((120, 392, 156, 410), fill=(70, 70, 72, 255))
    d.rounded_rectangle((116, 424, 160, 452), 6, fill=(224, 218, 204, 255))
    d.line((190, 392, 190, 430), fill=(180, 180, 178, 255), width=6)
    for x, y, colour in ((262, 456, WHITE), (324, 456, ROSE), (262, 418, SAGE), (324, 418, HONEY)):
        cup(x, y, colour)
    picture(0, coffee)
    for x, colour in ((224, (120, 78, 48)), (264, (84, 52, 34))):            # two jars of beans
        d.rounded_rectangle((x, 722, x + 34, 797), 6, fill=(186, 196, 192, 255))
        d.rectangle((x + 3, 746, x + 31, 794), fill=colour + (255,))
        d.rectangle((x + 2, 714, x + 32, 724), fill=(150, 106, 66, 255))
    plant(352, 797, 50, 46, 10, 36, 22)
    for (x, y, w, h), colour in zip(BOOKS, (ROSE, WHITE, (70, 96, 86), HONEY, (84, 60, 48), (60, 80, 106), (140, 74, 62))):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(3, 4, 4, .4))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    plant(2338, 436, 46, 44, 12, 42, 26)
    d.polygon([(2040, 650), (2085, 628), (2130, 650)], fill=(44, 42, 42, 255))   # the lantern
    d.rectangle((2040, 644, 2130, 773), outline=(44, 42, 42, 255), width=7)
    d.rectangle((2047, 651, 2123, 766), fill=(170, 140, 92, 255))
    d.line((2085, 651, 2085, 766), fill=(44, 42, 42, 255), width=4)
    picture(1, cake)
    plant(2352, 774, 46, 42, 8, 34, 22)
    for x in LAMPS:                                                          # the lamps hang on their cables
        d.line((x, 0, x, 140), fill=(34, 32, 32, 255), width=5)
        d.ellipse((x - 20, 194, x + 20, 230), fill=(strip,) * 3 + (255,))
        d.pieslice((x - 74, 136, x + 74, 284), 180, 360, fill=GREEN)
        d.arc((x - 70, 140, x + 70, 280), 190, 300, fill=EDGE, width=3)
        d.rectangle((x - 12, 128, x + 12, 144), fill=BRASS)
    return np.asarray(c.convert("RGB"), np.float32)


def things():
    def tinted(name, colour, out):
        a = np.asarray(Image.open(RES / name).convert("RGBA"), np.float32).copy()
        a[..., :3] = np.clip(a[..., :3] * np.array(colour) * EXPOSURE, 0, 255)
        Image.fromarray(a.astype("uint8"), "RGBA").save(RES / out, optimize=True)

    for name, colour in {"notebook": (.60, .78, .70), "mug": (.66, .84, .78), "books": (.86, .76, .66), "plant": (.92, .92, .88),
                         "clock": (.88, .82, .74), "pencils": (.86, .82, .74), "pen": (1, 1, 1), "remote": (.86, .84, .80)}.items():
        tinted(f"item_{name}.png", colour, f"cafe_item_{name}.png")
    for name in ("cat_house", "cat_step", "cat_ledge"):
        tinted(f"{name}.png", (.82, .76, .70), f"cafe_{name}.png")


# ------------------------------------------------------------ the street outside
SKY = {"day": ((132, 170, 206), (216, 228, 234)), "sunset": ((112, 112, 150), (244, 176, 124)), "night": ((14, 18, 36), (40, 42, 64))}
LIGHT = {"day": (1, 1, 1), "sunset": (.80, .62, .56), "night": (.20, .20, .30)}
LIT = {"day": 0, "sunset": .22, "night": .30}


def view(hour):
    """A row of old houses with small shops, on a street that does not exist."""
    rnd = random.Random(11)
    top, low = (np.array(v, np.float32) for v in SKY[hour])
    down = np.linspace(0, 1, 420)[:, None, None]
    a = np.zeros((DESK, W, 3), np.float32)
    n = noise(W, 420, 260, 34, 5) + .5 * noise(W, 420, 90, 16, 8)
    cloud = np.clip(((n - n.min()) / (n.max() - n.min()) - .5) * 2.4, 0, 1)[..., None] * (.18 if hour == "night" else .55)
    a[:420] = (top + (low - top) * down) * (1 - cloud) + np.array({"day": (246, 248, 250), "sunset": (252, 204, 168), "night": (54, 56, 78)}[hour]) * cloud
    image = Image.fromarray(np.clip(a, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(image)
    if hour == "night":
        for _ in range(90):
            v = rnd.randint(70, 160)
            d.point((rnd.uniform(0, W), rnd.uniform(0, 200)), fill=(v, v, v + 10))
    lit = lambda colour, k=1: tuple(int(min(255, v * k * s)) for v, s in zip(colour, LIGHT[hour]))
    glow, x, i = (232, 184, 112) if hour != "night" else (206, 158, 92), -40, 0
    walls = ((196, 172, 146), (170, 128, 108), (186, 186, 172), (206, 188, 150), (150, 136, 130), (178, 150, 134), (160, 172, 170))
    awnings = ((140, 70, 60), (62, 96, 82), (170, 134, 74), (76, 90, 120))
    while x < W:
        w, roof, wall = rnd.randint(230, 330), rnd.randint(150, 290), walls[i % len(walls)]
        if i % 3 == 1:                                                       # a gable
            d.polygon([(x - 6, roof), (x + w / 2, roof - 100), (x + w + 6, roof)], fill=lit((112, 84, 74)))
        elif i % 3 == 2:                                                     # a slate roof with a window
            d.polygon([(x - 4, roof), (x + 22, roof - 74), (x + w - 22, roof - 74), (x + w + 4, roof)], fill=lit((92, 96, 106)))
            d.rectangle((x + w / 2 - 20, roof - 58, x + w / 2 + 20, roof - 8), fill=lit((214, 208, 196)))
            d.rectangle((x + w / 2 - 14, roof - 52, x + w / 2 + 14, roof - 8), fill=glow if hour != "day" and i % 2 else lit((108, 124, 136)))
        chimney = x + w * rnd.uniform(.16, .8)
        d.rectangle((chimney, roof - 92, chimney + 26, roof - 20), fill=lit((128, 90, 78)))
        d.rectangle((x, roof, x + w, 860), fill=lit(wall))
        d.rectangle((x, roof, x + w, roof + 12), fill=lit(wall, 1.14))
        d.rectangle((x + w - 5, roof, x + w, 860), fill=lit(wall, .72))
        columns = 3 if w < 290 else 4
        for y in range(roof + 44, 560, 128):
            for k in range(columns):
                cx = x + w * (k + .5) / columns
                on = rnd.random() < LIT[hour]
                d.rectangle((cx - 25, y - 5, cx + 25, y + 78), fill=lit(wall, 1.2))
                d.rectangle((cx - 20, y, cx + 20, y + 72), fill=glow if on else lit((98, 114, 128)))
                d.line((cx, y, cx, y + 72), fill=lit(wall, 1.2), width=3)
                d.line((cx - 20, y + 28, cx + 20, y + 28), fill=lit(wall, 1.2), width=3)
                d.rectangle((cx - 30, y + 76, cx + 30, y + 83), fill=lit(wall, .8))
        d.rectangle((x + 14, 664, x + w - 14, 856), fill=lit((70, 66, 64)))  # the shop
        # The shops are right beside the board, so they shine less than the windows above.
        shop = {"day": lit((144, 154, 158)), "sunset": (196, 154, 100), "night": (112, 86, 56)}[hour]
        d.rectangle((x + 26, 690, x + w - 90, 836), fill=shop)
        d.rectangle((x + w - 76, 690, x + w - 28, 856), fill=shop)
        d.polygon([(x + 10, 640), (x + w - 10, 640), (x + w + 4, 694), (x - 4, 694)], fill=lit(awnings[i % 4], 1 if hour != "night" else 1.8))
        x += w
        i += 1
    d.rectangle((0, 860, W, 930), fill=lit((168, 162, 154)))                 # pavement and street
    d.rectangle((0, 926, W, DESK), fill=lit((112, 112, 116)))
    for px in (300, 1070, 1580, 2220):                                        # street lamps
        d.rectangle((px - 5, 380, px + 5, 900), fill=lit((52, 54, 56)))
        d.rounded_rectangle((px - 16, 330, px + 16, 384), 8, fill=(255, 220, 150) if hour != "day" else lit((214, 210, 196)))
        d.rectangle((px - 20, 322, px + 20, 332), fill=lit((52, 54, 56)))
    a = np.asarray(image.filter(ImageFilter.GaussianBlur(2.2)), np.float32)
    if hour != "day":
        lamps = Image.new("RGB", image.size)
        q = ImageDraw.Draw(lamps)
        for px in (300, 1070, 1580, 2220):
            q.ellipse((px - 60, 297, px + 60, 417), fill=(150, 104, 54))
        a = a + np.asarray(lamps.filter(ImageFilter.GaussianBlur(46)), np.float32) * (.8 if hour == "night" else .35)
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(RES / f"view_street_{hour}.jpg", quality=86)


if __name__ == "__main__":
    with ProcessPoolExecutor(3) as pool:
        views = [pool.submit(view, hour) for hour in SKY]
        tools.rooms("cafe_", H, paint)
        around = [(x, x, 230, 0, 330, .62) for x in LAMPS] + [(208, 208, 240, 0, 300, .34), (2195, 2195, 240, 0, 300, .34)]
        tools.light("cafe_", paint, lines=around + [(0, W, DESK, 1, 360, .55), (0, W, DESK, -1, 220, .2)])
        things()
        for job in views:
            job.result()
    tools.small_picture("cafe", "cafe_", (.44, .40, .40), reach=(.62, .45, .25), behind="view_street_night",
                        frame=lambda grey: grey * np.array((.66, .48, .36)), cork=(.88, .78, .66))
    print("done")
