#!/usr/bin/env python3
"""Paints the scene of the login page: a kitten at the window at night, a glowing leaf, and thoughts that fly up as notes.

Usage:  python3 scripts/generate_login.py          (after generate_highrise.py, generate_cat.py, generate_leaf.py, generate_notes.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/login_night.jpg, login_sunset.jpg, login_day.jpg   without the leaf, which floats
        login_leaf.png                          the leaf, for all three
        ../Views/Shared/LoginLayout.swift       where the leaf is
"""
import random
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Sources/CozyQuickNoteDesk/Resources"
W, H, DESK = 2400, 1560, 1215
LEAF = (930, 640)
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)

LOOKS = {
    "night": dict(low=(.20, .17, .30), haze=.26, lights=1.0, room=(.16, .20, .36), lamp=1.0, moon=True, grade=(.95, .98, 1.10), dark=(.035, .04, .085), leaf=1.0, view=.80),
    "sunset": dict(low=(1.0, .52, .28), haze=.34, lights=.55, room=(.50, .30, .30), lamp=.8, moon=False, grade=(1.05, .97, .95), dark=(.10, .045, .075), leaf=.62, view=.80),
    "day": dict(low=(.93, .90, .84), haze=.14, lights=0, room=(.55, .60, .66), lamp=.35, moon=False, grade=(1.0, 1.0, 1.02), dark=(.07, .115, .15), leaf=.34, view=.86),
}
# middle, size, turn, how far out of focus, how clearly seen, design, paper
NOTES = [(1015, 300, 112, -13, 0, .97, "ringBinder", (255, 230, 143)), (872, 176, 86, 15, 0, .93, "tapedBear", (255, 199, 163)),
         (716, 118, 64, -20, .7, .86, "spiralTab", (204, 189, 240)), (1010, 92, 54, 24, 1.3, .74, "tornCupcake", (247, 184, 209)),
         (556, 150, 48, 22, 1.6, .70, "tapePad", (252, 242, 217)), (1205, 420, 62, 16, 1.1, .80, "spiralBear", (189, 219, 163)),
         (1220, 196, 42, -24, 2.0, .58, "ringBinder", (255, 230, 143))]
WIDTHS = (1, .93, .80, .72, .88, .84, .9)


def numbers(image):
    return np.asarray(image, np.float32) / 255


def picture(a, mode=None):
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"), mode)


def blur(a, radius):
    """A large blur is made on a smaller picture; the eye sees no difference."""
    step, image = max(1, int(radius // 6)), picture(a)
    if step == 1:
        return numbers(image.filter(ImageFilter.GaussianBlur(radius)))
    small = image.resize((image.width // step, image.height // step), Image.BOX).filter(ImageFilter.GaussianBlur(radius / step))
    return numbers(small.resize(image.size, Image.BICUBIC))


def three(a):
    return np.repeat(a, 3, 2)


def glow(cx, cy, rx, ry):
    return np.exp(-(((X - cx) / rx) ** 2 + ((Y - cy) / ry) ** 2))[..., None]


def stationery(name, size, colour):
    paper = numbers(Image.open(RES / f"note_{name}_paper.png").convert("RGBA").resize((size, size), Image.LANCZOS)).copy()
    paper[..., :3] *= np.array(colour) / 255 * np.array((1.02, .99, .90))
    note = picture(paper, "RGBA")
    note.alpha_composite(Image.open(RES / f"note_{name}_deco.png").convert("RGBA").resize((size, size), Image.LANCZOS))
    return note


def leaf():
    """Light from inside, and along its edge."""
    image = Image.open(RES / "leaf.png").convert("RGBA").resize((372, 479), Image.LANCZOS).rotate(-20, Image.BICUBIC, expand=True)
    a = numbers(image)
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    inside = np.exp(-(((x - w / 2 + 10) / 150) ** 2 + ((y - h / 2 - 10) / 190) ** 2))[..., None]
    cover = a[..., 3:]
    edge = np.clip(cover - blur(three(cover), 7)[..., :1], 0, 1)
    colour = a[..., :3] * np.array((.84, .98, .66)) * (.62 + .40 * inside) + np.array((1, .93, .55)) * inside ** 2 * .13 + edge * np.array((.85, 1, .62)) * .55
    return picture(np.dstack([colour, np.clip(cover * 1.2, 0, 1) * .97]), "RGBA")


def city(name, look, rnd):
    view = Image.open(RES / f"view_skyline_{name}.jpg").convert("RGB").crop((620, 60, 2020, 850)).resize((W, 1354), Image.LANCZOS)
    a = np.zeros((H, W, 3), np.float32)
    a[:1354] = numbers(view)
    a[1354:] = a[1353]
    a = blur(a, 2.6)
    a = np.clip((a - .10) * 1.35 + .05, 0, 1) if name == "night" else np.clip((a - .5) * 1.12 + .5, 0, 1)
    a = a * np.array(look["grade"]) * look["view"] + glow(980, 560, 1500, 240) * np.array(look["low"]) * look["haze"]
    if look["moon"]:
        disc = np.clip((66 - np.sqrt((X - 600) ** 2 + (Y - 300) ** 2)) / 2.5, 0, 1)[..., None]
        face = (.90 + .10 * np.sin(X / 17 + np.sin(Y / 13) * 1.6) * np.cos(Y / 21))[..., None]
        a = a * (1 - disc) + disc * np.array((1, .95, .84)) * face
        a += (glow(600, 300, 150, 150) * .30 + glow(600, 300, 430, 400) * .26) * np.array((.72, .74, .95))
    if name == "sunset":
        a += glow(1050, 500, 240, 200) * np.array((1, .62, .30)) * .75 + glow(1050, 500, 70, 70) * np.array((1, .9, .7)) * .8
    if look["lights"]:                                                       # the lights of the streets, out of focus
        image = Image.new("RGB", (W, H))
        d = ImageDraw.Draw(image, "RGBA")
        colours = ((255, 196, 118), (255, 168, 88), (255, 226, 176), (255, 214, 150), (150, 190, 255), (255, 120, 96))
        for _ in range(520):
            near = rnd.random() ** .8
            x, y, r = rnd.uniform(-40, W + 40), 640 + near * 640, 5 + near ** 1.5 * 40 * rnd.uniform(.5, 1.15)
            colour, cover = rnd.choices(colours, (5, 4, 4, 4, 1.2, .8))[0], int((150 - 88 * near) * rnd.uniform(.35, 1) * look["lights"])
            d.ellipse((x - r, y - r, x + r, y + r), fill=colour + (cover,))
            if r > 14:
                d.ellipse((x - r, y - r, x + r, y + r), outline=colour + (min(255, cover + 38),), width=2)
        a = 1 - (1 - np.clip(a, 0, 1)) * (1 - numbers(image.filter(ImageFilter.GaussianBlur(1.6))) * .80)
    return blur(a, 1.2)


def rain(a, rnd):
    """Drops on the glass. Each one shows the city upside down."""
    drops, shine = Image.new("L", (W, H)), Image.new("L", (W, H))
    d, s = ImageDraw.Draw(drops), ImageDraw.Draw(shine)
    for _ in range(620):
        x, y, r = rnd.uniform(0, W), rnd.uniform(0, DESK), rnd.choice((1.6, 2, 2.6, 3.4, 5, 7.5)) * rnd.uniform(.8, 1.2)
        d.ellipse((x - r, y - r * 1.15, x + r, y + r * 1.25), fill=205)
        s.ellipse((x - r * .5, y - r * .75, x + r * .05, y - r * .2), fill=235)
        if r > 6.5 and rnd.random() < .55:
            d.line((x, y - rnd.uniform(60, 230), x + rnd.uniform(-3, 3), y), fill=54, width=3)
    wet = numbers(drops.filter(ImageFilter.GaussianBlur(.8)))[..., None]
    return a * (1 - wet * .55) + blur(np.roll(a[::-1], -120, 0), 3) * wet * .62 + numbers(shine.filter(ImageFilter.GaussianBlur(.7)))[..., None] * .42


def kitten(a, look):
    """Dark against the window, with the light of the lamp on one side and that of the leaf on the other."""
    box, size, (left, top) = (1116, 1408, 1488, 1760), (1004, 950), (70, 560)     # CatPose.window
    sheet = Image.open(RES / "cat_cream.png").convert("RGBA").crop(box).resize(size, Image.BICUBIC).filter(ImageFilter.UnsharpMask(3, 90, 2))
    cat = np.zeros((H, W, 4), np.float32)
    cat[top:top + size[1], left:left + size[0]] = numbers(sheet)[:H - top]
    cover, fur = cat[..., 3:], cat[..., :3].mean(-1, keepdims=True) / .75

    def rim(dx, dy, radius):
        return blur(three(np.clip(cover - np.roll(np.roll(cover, dx, 1), dy, 0), 0, 1)), radius) * cover * fur

    body = cat[..., :3] * (np.array(look["room"]) + glow(330, 900, 300, 520) * np.array((1, .58, .27)) * .42 * look["lamp"])
    body += rim(-26, 16, 6) * np.array((.70, 1, .50)) * look["leaf"] + rim(24, 10, 6) * np.array((1, .62, .30)) * 1.05 * look["lamp"]
    body += rim(0, 18, 5) * np.array(look["low"]) * (.75 if look["moon"] else 1)
    a = a * (1 - .72 * glow(left + 492, DESK + 118, 330, 34)) * (1 - .45 * glow(left + 500, DESK + 150, 470, 95))
    return a * (1 - cover) + body * cover


def scene(name):
    look, rnd = LOOKS[name], random.Random(12)
    lamp, dark, (lx, ly) = look["lamp"], np.array(look["dark"]), LEAF
    a = rain(city(name, look, rnd), rnd)
    for x in (300, 1130):                                                    # a thin window frame
        bar = np.clip(np.clip(1 - np.abs(X - x) / 11, 0, 1) * 4, 0, 1)[..., None]
        a = a * (1 - bar) + bar * dark * 1.1 + np.clip(1 - np.abs(X - x + 9) / 2.2, 0, 1)[..., None] * np.array((1, .74, .44)) * .20 * lamp
    # the desk is polished: the lights lie on it
    desk, down = np.clip((Y - DESK) / 3, 0, 1)[..., None], np.clip((Y - DESK) / (H - DESK), 0, 1)[..., None]
    mirror = blur(np.concatenate([a[:DESK], a[DESK - 1:DESK - 1 - (H - DESK):-1]], 0), 17)
    wood = np.zeros_like(a)
    wood[DESK:] = numbers(Image.open(RES / "wood.jpg").convert("RGB").resize((W, H - DESK)))
    top = wood * np.array(look["room"]) + mirror * (.52 * (1 - down) ** 1.6) + glow(120, DESK + 140, 620, 250) * np.array((1, .60, .28)) * .42 * lamp
    a = a * (1 - desk) + top * desk + np.exp(-((Y - DESK) / 2.6) ** 2)[..., None] * np.array((1, .80, .55)) * .30 * lamp
    a += glow(-60, 900, 620, 620) * np.array((1, .56, .24)) * .40 * lamp     # a lamp outside the picture
    green = np.array((.62, 1, .42)) * look["leaf"]
    a += (glow(lx, ly, 470, 430) * .24 + glow(lx, ly, 240, 240) * .24 + glow(lx - 120, DESK + 90, 420, 70) * .20) * green
    # the thoughts
    notes, halo = Image.new("RGBA", (W, H)), Image.new("L", (W, H))
    for (x, y, size, turn, soft, seen, design, colour), wide in zip(NOTES, WIDTHS):
        note = stationery(design, size * 2, colour).resize((int(size * 2 * wide), size * 2), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True)
        if soft:
            note = note.filter(ImageFilter.GaussianBlur(soft))
        note.putalpha(note.getchannel("A").point(lambda v, k=seen: int(v * k)))
        place = (max(0, int(x - note.width / 2)), max(0, int(y - note.height / 2)))
        notes.alpha_composite(note, place)
        halo.paste(int(150 * seen), place, note.getchannel("A"))
    a += blur(three(numbers(halo)[..., None]), 30) * np.array((1, .86, .55)) * .42 * look["leaf"]
    n = numbers(notes)
    a = a * (1 - n[..., 3:]) + n[..., :3] * n[..., 3:]
    sparks = Image.new("L", (W, H))
    d = ImageDraw.Draw(sparks)
    for _ in range(170):
        t = rnd.random()
        x = lx + np.sin(t * 7 + rnd.uniform(-.5, .5)) * (70 + t * 300) + rnd.gauss(0, 46)
        y, r = ly + 150 - t * 690 + rnd.gauss(0, 40), rnd.choice((1.4, 1.8, 2.4, 3.6)) * (1.15 - t * .5)
        d.ellipse((x - r, y - r, x + r, y + r), fill=int(255 * (1 - t * .6)))
    s = three(numbers(sparks)[..., None])
    a += (blur(s, .9) * .9 + blur(s, 7) * 1.7) * np.array((1, .95, .55)) * (.95 if name != "day" else .55)
    a = kitten(a, look)
    # a plant close to the eye
    plant = Image.open(RES / "item_plant.png").convert("RGBA")
    plant = plant.crop((0, 0, plant.width, int(plant.height * .72)))
    plant = plant.resize((760, int(760 * plant.height / plant.width)), Image.BICUBIC).rotate(24, Image.BICUBIC, expand=True)
    front = Image.new("RGBA", (W, H))
    front.alpha_composite(plant, (0, H - 520), (220, 0))
    q = numbers(front.filter(ImageFilter.GaussianBlur(13)))
    a = a * (1 - q[..., 3:] * .96) + q[..., :3] * np.array(look["room"]) * .75 * q[..., 3:]
    # a quiet, dark place for the words
    right = np.clip((X - 1130) / 760, 0, 1)[..., None]
    right = right * right * (3 - 2 * right)
    a = blur(a, 14) * right + a * (1 - right)
    a = a * (1 - right * .86) + dark * right * .92
    a *= 1 - np.clip(1 - Y / 230, 0, 1)[..., None] ** 1.5 * .50
    low = np.clip((Y - 1330) / 230, 0, 1)[..., None]
    a = a * (1 - low * .62) + dark * low * .35
    a *= .60 + .40 * np.clip(1 - (((X - W * .42) / (W * .80)) ** 2 + ((Y - H * .48) / (H * .86)) ** 2), 0, 1)[..., None] ** .6
    a = a / (1 + np.maximum(a - .80, 0) * .9) + np.random.RandomState(4).normal(0, .0085, (H, W, 1))
    picture(a).save(RES / f"login_{name}.jpg", quality=86, optimize=True)


if __name__ == "__main__":
    with ProcessPoolExecutor(3) as pool:
        list(pool.map(scene, LOOKS))
    image = leaf()
    image.save(RES / "login_leaf.png", optimize=True)
    x, y = LEAF[0] - image.width // 2, LEAF[1] - image.height // 2
    (ROOT / "Sources/CozyQuickNoteDesk/Views/Shared/LoginLayout.swift").write_text(f"""import CoreGraphics

/// Where things are in the pictures login_*.jpg, in their pixels. Generated by scripts/generate_login.py.
enum LoginLayout {{
    static let size = CGSize(width: {W}, height: {H})
    static let leaf = CGRect(x: {x}, y: {y}, width: {image.width}, height: {image.height})
    /// From here on it is dark enough for words.
    static let words: CGFloat = 1430
}}
""")
    print("done")
