#!/usr/bin/env python3
"""Paints the second room, the "Night studio": dark slats, black oak, and light strips instead of the string of bulbs.

Everything stands where it stands in the first room (Views/Room/RoomLayout.swift), so all controls fit both.

Usage:  python3 scripts/generate_studio.py          (after generate_assets.py and generate_cat.py)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/studio_<name>     the same names as for the first room, and
        studio_led.jpg         the strips themselves with their soft edge; the app colours them
        studio_light_bulbs.jpg how far their light reaches
        studio_season_<season>_<name>   only the ivy changes
        small_study.jpg, small_studio.jpg   for the choice in Settings
        wall_stars.jpg, wall_starsGlow.jpg   a wall with a night sky, for both rooms
"""
import math
import os
import random
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import season_lib as season  # noqa: E402
from studio_lib import book, cluster, ivy_strand, noise, pot, put, wood  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Sources/CozyQuickNoteDesk/Resources"
LAYOUT = (ROOT / "Sources/CozyQuickNoteDesk/Views/Room/RoomLayout.swift").read_text()
W, H, DESK, TOP = 2400, 1500, 1165, 860
LIGHTER = 1.4                                      # all pictures of this room are painted lighter, and RoomStyle.exposure takes it
                                                   # back: so much light comes together here that it would reach its limit
PLAIN = 95                                         # a strip that is switched off
if season.SEASON:
    ivy_strand = season.ivy_strand

NUMBER = r"(-?[\d.]+)"
RECT = rf"CGRect\(x: {NUMBER}, y: {NUMBER}, width: {NUMBER}, height: {NUMBER}\)"


def pixels(found):
    x, y, w, h = (float(v) for v in found)
    return round(x * W), round(y * H), round(w * W), round(h * H)


FRAMES = [(float(m[0]) * W, float(m[1]) * H, float(m[2]) * W, float(m[3]) * H, float(m[4]), pixels(m[5:9])) for m in re.findall(
    rf"\(CGPoint\(x: {NUMBER}, y: {NUMBER}\), CGSize\(width: {NUMBER}, height: {NUMBER}\), {NUMBER},\s*{RECT}\)", LAYOUT)]
BOOKS = [pixels(m) for m in re.findall(rf"\({RECT}, (?:true|false)\)", LAYOUT)]
BOOKS_FRONT = pixels(re.search(rf"booksFront = {RECT}", LAYOUT).groups())
assert len(FRAMES) == 2 and len(BOOKS) == 7


def smooth(w, h, base, amount, seed, grain=2):
    n = noise(w, h, grain, grain, seed)
    n = (n - n.mean()) / (n.std() + 1e-6)
    return Image.fromarray(np.clip(np.array(base)[None, None, :] + n[..., None] * amount, 0, 255).astype("uint8")).convert("RGBA")


def dark(image, light, colour):
    """The same thing in black: less light, and little of its colour."""
    a = np.asarray(image.convert("RGBA"), np.float32).copy()
    grey = a[..., :3].mean(-1, keepdims=True)
    a[..., :3] = np.clip((grey + (a[..., :3] - grey) * colour) * light * LIGHTER, 0, 255)
    return Image.fromarray(a.astype("uint8"), "RGBA")


def paint(kind, hole=None, strip=PLAIN, shelf=None):
    """kind: "wall" (its own), "window", or "open" (without a wall). hole, strip and shelf fill what the app fills."""
    rnd = random.Random(5)
    season.own.seed(77)
    c = smooth(W, H, (92, 90, 92), 1.2, 3, 3)
    d = ImageDraw.Draw(c)
    if kind == "wall":
        for x in range(0, W, 22):
            for i in range(22):
                v = 40 if i < 6 else 60 + 36 * math.sin((i / 22 - .27) / .73 * math.pi)
                d.line((x + i, 0, x + i, DESK), fill=(int(v), int(v * .97), int(v * .96), 255))
        c.paste(smooth(1560, DESK, (110, 107, 108), 1.0, 9), (420, 0))
        for x in (420, 1980):
            d.line((x, 0, x, DESK), fill=(30, 28, 28, 255), width=5)
    else:
        d.rectangle((0, 0, W, DESK), fill=(hole,) * 3 + (255,))
        if kind == "window":
            for a in ((0, 0, 24, DESK), (394, 0, 416, DESK), (926, 0, 942, DESK), (1458, 0, 1474, DESK), (1984, 0, 2006, DESK),
                      (W - 24, 0, W, DESK), (0, DESK - 26, W, DESK), (0, 826, 404, 842)):
                d.rectangle(a, fill=(36, 34, 35, 255))
                d.line((a[0] + 3, a[1], a[0] + 3, a[3]), fill=(76, 72, 72, 255), width=2)
            c.paste(smooth(404, DESK - 842, (110, 107, 108), 1.0, 9), (0, 842))
    # the ceiling with its strip
    d.rectangle((0, 0, W, 46), fill=(150, 147, 146, 255))
    d.rectangle((0, 46, W, 58), fill=(58, 56, 56, 255))
    d.rectangle((0, 49, W, 54), fill=(strip,) * 3 + (255,))
    # the desk, and the strip behind it
    c.paste(wood(W, H - DESK, seed=14, base=(76, 68, 63), plank=168, ring=46).convert("RGBA"), (0, DESK))
    d.line((0, DESK, W, DESK), fill=(18, 16, 16, 255), width=5)
    d.rectangle((0, DESK - 6, W, DESK - 3), fill=(strip,) * 3 + (255,))
    edge = Image.new("RGBA", (W, 40), (0, 0, 0, 255))
    edge.putalpha(Image.fromarray((np.linspace(130, 0, 40)[:, None] * np.ones((1, W))).astype("uint8")))
    c.alpha_composite(edge, (0, DESK + 3))

    def plank(x0, x1, y):
        if kind == "wall":
            s = Image.new("RGBA", c.size)
            ImageDraw.Draw(s).rectangle((x0 + 4, y + 22, x1 + 4, y + 52), fill=(0, 0, 0, 120))
            c.alpha_composite(s.filter(ImageFilter.GaussianBlur(18)))
        c.paste(wood(x1 - x0, 30, seed=y, base=(60, 55, 53), ring=16).convert("RGBA"), (x0, y))
        d.line((x0, y, x1, y), fill=(106, 100, 98, 255), width=2)
        d.rectangle((x0 + 14, y + 28, x1 - 14, y + 31), fill=(strip,) * 3 + (255,))

    def plant(cx, foot, w, h, leaves, size, spread, colour):
        cluster(c, cx, foot - h + 28, leaves, spread, size, "narrow", rnd, tones=("deep", "deep", "mid"))
        put(c, pot(w, h, colour, taper=.86), (cx - w // 2, foot - h), shadow=(5, 6, 6, .5))

    def picture(number, drawing):
        """A black frame. Its opening is exactly where the app puts your photo."""
        mx, my, w, h, angle, _ = FRAMES[number]
        z, edge_ = 3, 9
        i = Image.new("RGBA", (round(w + 2 * edge_) * z, round(h + 2 * edge_) * z), (28, 26, 26, 255))
        e = ImageDraw.Draw(i)
        area = (edge_ * z, edge_ * z, i.width - edge_ * z - 1, i.height - edge_ * z - 1)
        e.rectangle(area, fill=(40, 38, 40, 255) if drawing == "moons" else (224, 219, 210, 255))
        cx, cy = i.width / 2, i.height / 2
        if shelf is not None:
            e.rectangle(area, fill=(shelf,) * 3 + (255,))
        elif drawing == "moons":
            for k in range(5):
                r, y = (35 if k == 2 else 29), cy + (k - 2) * 92
                e.ellipse((cx - r, y - r, cx + r, y + r), fill=(226, 220, 206, 255))
                move = {0: -12, 1: -22, 3: 22, 4: 12}.get(k)
                if move:
                    e.ellipse((cx - r + move - 1, y - r - 1, cx + r + move + 1, y + r + 1), fill=(40, 38, 40, 255))
        else:
            for k in range(6):
                line = [(x, cy + 110 - k * 44 + math.sin(x / 52 + k * .8) * (13 + k * 4) - abs(x - cx) * .05 * k) for x in range(area[0] + 6, area[2] - 4, 4)]
                e.line(line, fill=(40, 38, 40, 255), width=7)
            e.ellipse((cx + 26, area[1] + 34, cx + 94, area[1] + 102), fill=(40, 38, 40, 255))
        turned = i.rotate(-angle, Image.BICUBIC, expand=True)
        turned = turned.resize((round(turned.width / z), round(turned.height / z)), Image.LANCZOS)
        put(c, turned, (round(mx - turned.width / 2), round(my - turned.height / 2)), shadow=(5, 8, 10, .55))

    def moon(cx, foot, r):
        g = np.mgrid[0:2 * r, 0:2 * r] - r
        q, n = np.sqrt(((g / r) ** 2).sum(0)), noise(2 * r, 2 * r, 14, 14, 4)
        n = (n - n.min()) / (n.max() - n.min()) * 255
        n = np.asarray(Image.fromarray(n.astype("uint8")).filter(ImageFilter.GaussianBlur(5)), np.float32)
        v = np.clip(176 - q ** 3 * 56 - (n - n.min()) / (n.max() - n.min()) * 52, 0, 255)
        c.alpha_composite(Image.fromarray(np.dstack([v, v * .97, v * .92, np.clip((1 - q) * r, 0, 1) * 255]).astype("uint8"), "RGBA"), (cx - r, foot - 2 * r - 6))
        d.rounded_rectangle((cx - r * .5, foot - 10, cx + r * .5, foot), 3, fill=(30, 28, 28, 255))

    def record(cx, cy, r):
        i = Image.new("RGBA", (r * 4, r * 4))
        e = ImageDraw.Draw(i)
        e.ellipse((0, 0, 4 * r - 1, 4 * r - 1), fill=(22, 21, 22, 255))
        for a in (20, 200):
            e.pieslice((8, 8, 4 * r - 8, 4 * r - 8), a, a + 26, fill=(42, 40, 42, 255))
        for k in range(12):
            q = 2 * r - 10 - k * r * .096
            e.ellipse((2 * r - q, 2 * r - q, 2 * r + q, 2 * r + q), outline=(48, 46, 48, 255), width=2)
        for q, colour in ((int(r * .66), (196, 150, 96, 255)), (7, (20, 20, 20, 255))):
            e.ellipse((2 * r - q, 2 * r - q, 2 * r + q, 2 * r + q), fill=colour)
        put(c, i.resize((2 * r, 2 * r), Image.LANCZOS), (cx - r, cy - r), shadow=(4, 6, 7, .5))

    for x, length in ((62, 520), (118, 380), (2322, 560), (2268, 330)):
        ivy_strand(c, x, -20, length, rnd, size=46, sway=20)
    plank(24, 392, 456)
    plank(24, 392, 797)
    plank(2010, 2380, 436)
    plank(2010, 2380, 774)
    # upper left: a plant that hangs down, a record and three books
    plant(110, 456, 96, 84, 14, 58, 40, (44, 42, 42))
    ivy_strand(c, 56, 420, 200, rnd, size=40, sway=12)
    record(238, 390, 62)
    for i, (h, colour) in enumerate(((104, (38, 36, 37)), (116, (200, 194, 184)), (98, (72, 68, 68)))):
        put(c, book(24, h, colour, rnd), (312 + i * 25, 456 - h), shadow=(3, 4, 4, .4))
    picture(0, "moons")
    moon(262, 797, 46)
    plant(352, 797, 50, 46, 8, 34, 20, (52, 49, 49))
    # upper right: your books
    colours = ((36, 34, 35), (206, 200, 190), (76, 72, 72), (46, 44, 45), (98, 93, 88), (32, 30, 31), (94, 62, 50))
    for (x, y, w, h), colour in zip(BOOKS, colours):
        put(c, book(w, h, colour, rnd), (x, y), shadow=(4, 5, 5, .45))
        if shelf is not None:
            d.rectangle((x, y, x + w - 1, y + h - 1), fill=(shelf,) * 3 + (255,))
    corners = [(2338 + 34 * math.cos(math.radians(a)), 400 + 34 * math.sin(math.radians(a))) for a in (90, 162, 234, 306, 18)]
    for i, corner in enumerate(corners):
        d.line((corner, corners[(i + 1) % 5]), fill=(190, 176, 150, 255), width=4)
        d.line((corner, (2341, 397)), fill=(150, 138, 118, 255), width=3)
    # lower right: the lantern and a picture
    d.rectangle((2040, 644, 2130, 773), outline=(30, 28, 28, 255), width=7)
    d.rectangle((2047, 651, 2123, 766), fill=(150, 128, 94, 255))
    d.line((2085, 651, 2085, 766), fill=(30, 28, 28, 255), width=5)
    picture(1, "hills")
    plant(2352, 774, 46, 42, 9, 34, 22, (52, 49, 49))
    return np.asarray(c.convert("RGB"), np.float32)


def save_picture(name, a, quality=88):
    a = a * LIGHTER + np.random.RandomState(5).normal(0, 1.0, a.shape[:2] + (1,))
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(RES / name, quality=quality)


def save_mask(name, white, black, height):
    free = (np.clip((white - black).mean(-1) / 255, 0, 1) * 255).astype("uint8")[:height]
    Image.merge("LA", (Image.new("L", (W, height), 255), Image.fromarray(free))).save(RES / name, optimize=True)


def rooms(prefix, height, paint=paint):
    """All pictures of one room. Another room brings its own `paint`."""
    save_picture(f"{prefix}room.jpg", paint("wall")[:height])
    for kind, name, mask in (("window", "room_window", "window_glass"), ("open", "room_open", "wall_free")):
        white, black = paint(kind, 255), paint(kind, 0)
        save_picture(f"{prefix}{name}.jpg", black[:height])
        save_mask(f"{prefix}{mask}.png", white, black, min(height, DESK))
    white, black = paint("wall", shelf=255), paint("wall", shelf=0)
    cover = 1 - np.clip((white - black).mean(-1) / 255, 0, 1)
    x0, y0, w0, h0 = BOOKS_FRONT
    inside = np.zeros_like(cover, bool)
    for x, y, w, h in BOOKS:
        inside[y:y + h, x:x + w] = True
    part = np.zeros_like(inside)
    part[y0:y0 + h0, x0:x0 + w0] = True
    cover[part & ~inside] = 0
    front = np.dstack([np.clip(LIGHTER * black / np.maximum(cover, .02)[..., None], 0, 255), cover * 255]).astype("uint8")
    for name, (x, y, w, h) in (("front_photo1", FRAMES[0][5]), ("front_photo2", FRAMES[1][5]), ("front_books", BOOKS_FRONT)):
        Image.fromarray(front[y:y + h, x:x + w], "RGBA").save(RES / f"{prefix}{name}.png", optimize=True)


def light(prefix="studio_", paint=paint, ceiling=56, shelves=((24, 392, 487), (24, 392, 828), (2010, 2380, 467), (2010, 2380, 805)), lines=None):
    """`lines` are the lights of a room without strips: x0, x1, y, down (1), up (-1) or both (0), how far, how strong."""
    mask = np.clip((paint("wall", strip=255) - paint("wall", strip=0)).mean(-1) / 255, 0, 1)[:DESK]
    soft = np.asarray(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(10)), np.float32) / 255
    Image.fromarray((np.clip(mask * .85 + soft * .42, 0, 1) * 255).astype("uint8")).convert("RGB").save(RES / f"{prefix}led.jpg", quality=88)
    yy, xx = np.mgrid[0:H // 4, 0:W // 4].astype(np.float32) * 4 + 2

    def strip(x0, x1, y, way, reach, power):
        dx, dy = np.maximum(0, np.maximum(x0 - xx, xx - x1)), (yy - y) * way if way else np.abs(yy - y)
        v = power / (1 + (dx / (reach * .6)) ** 2 + (np.maximum(dy, 0) / reach) ** 2) ** 1.25
        return v * np.where(dy >= 0, 1, np.exp(np.minimum(dy, 0) / 9))

    if lines is None:
        lines = [(0, W, ceiling, 1, 190, .95), (0, W, DESK - 4, -1, 150, .85), (0, W, DESK, 1, 300, .62)]
        lines += [(x0, x1, y, 1, 125, .9) for x0, x1, y in shelves]
    total = .10 + sum(strip(*line) for line in lines)
    total = np.clip(total, 0, 1) ** .58                # the light reaches far into the room, and is no stronger beside the strips
    Image.fromarray((total * 255).astype("uint8")).convert("RGB").save(RES / f"{prefix}light_bulbs.jpg", quality=94)


def things():
    # The lamp is the one of the first room: it looks best, and its light was made for it.
    looks = {"mug": (.34, .1), "pencils": (.62, .35), "books": (.44, .12), "notebook": (.52, .15), "pen": (1.5, .1),
             "clock": (.86, .25), "remote": (.70, .9)}
    for name, (shade, colour) in looks.items():
        dark(Image.open(RES / f"item_{name}.png"), shade, colour).save(RES / f"studio_item_{name}.png", optimize=True)
    image = Image.open(RES / "item_plant.png").convert("RGBA")                # green leaves, a black pot
    a, b = np.asarray(dark(image, .8, .8)).copy(), np.asarray(dark(image, .42, .1))
    raw = np.asarray(image).astype(int)
    clay = raw[..., 0] > raw[..., 1] + 12
    clay[:int(len(clay) * .72)] = False
    a[clay] = b[clay]
    Image.fromarray(a, "RGBA").save(RES / "studio_item_plant.png", optimize=True)
    for name in ("cat_house", "cat_step", "cat_ledge"):
        dark(Image.open(RES / f"{name}.png"), .5, .12).save(RES / f"studio_{name}.png", optimize=True)


def small_picture(name, prefix, daylight, reach=None, behind=None, frame=lambda grey: grey, cork=(1, 1, 1)):
    """A room as you choose it in Settings. `reach` is the colour of the strips; `behind` is seen through the window."""
    items = re.findall(rf"\(\.(\w+), {RECT}\)", LAYOUT)
    fx, fy, fw, fh = pixels(re.search(rf"boardFrame = {RECT}", LAYOUT).groups())
    image = Image.open(RES / f"{prefix}{'room_window' if behind else 'room'}.jpg").convert("RGBA")
    things = Image.new("RGBA", image.size)
    for item, *area in items:
        x, y, w, h = pixels(area)
        own = RES / f"{prefix}item_{item}.png"
        things.alpha_composite(Image.open(own if own.exists() else RES / f"item_{item}.png").convert("RGBA").resize((w, h), Image.LANCZOS), (x, y))
    image.alpha_composite(things)
    a = np.asarray(image.convert("RGB"), np.float32) / 255
    board = np.asarray(Image.open(RES / "board.jpg").convert("RGB").resize((round(fw * .8), round(fh * .8)), Image.LANCZOS), np.float32) / 255
    if prefix:
        lit = np.array(daylight, np.float32)[None, None]
        if reach:
            far = np.asarray(Image.open(RES / f"{prefix}light_bulbs.jpg").convert("L").resize((W, H), Image.BICUBIC), np.float32)[..., None] / 255
            lit = lit + far * np.array(reach)
        a = a / LIGHTER * lit
        if behind:
            free = np.asarray(Image.open(RES / f"{prefix}window_glass.png").convert("LA"), np.float32)[..., 1:] / 255 * (1 - np.asarray(things, np.float32)[:DESK, :, 3:] / 255)
            a[:DESK] += np.asarray(Image.open(RES / f"{behind}.jpg").convert("RGB").resize((W, DESK)), np.float32) / 255 * free
        if reach:
            a[:DESK] += np.asarray(Image.open(RES / f"{prefix}led.jpg").convert("L"), np.float32)[..., None] / 255 * (1 + (np.array(reach) - 1) * .6) * .8
        edge = np.ones(board.shape[:2] + (1,), bool)
        edge[24:-24, 24:-24] = False
        board = np.where(edge, frame(board.mean(-1, keepdims=True)), board) * np.array(cork)
    x, y = fx + round(fw * .1), 1178 - board.shape[0]
    a[y:y + board.shape[0], x:x + board.shape[1]] = board
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).resize((480, 300), Image.LANCZOS).save(RES / f"small_{name}.jpg", quality=88)


def stars():
    r = np.random.RandomState(8)
    yy, xx = np.mgrid[0:DESK, 0:W].astype(np.float32)
    band = np.exp(-(((yy - 300 - (xx - 700) * .30) / 170) ** 2))
    clouds = sum(noise(W, DESK, s, s, 40 + s) * k for s, k in ((190, .5), (70, .3), (24, .2)))
    clouds = (clouds - clouds.min()) / (clouds.max() - clouds.min())
    clouds = np.asarray(Image.fromarray((clouds * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(26)), np.float32) / 255
    milk = np.clip(band * (clouds * 1.5 - .30), 0, 1)
    base = np.stack([30 + 14 * yy / DESK, 36 + 18 * yy / DESK, 58 + 26 * yy / DESK], -1) + milk[..., None] * np.array((60, 62, 72))
    Image.fromarray(np.clip(base + r.normal(0, 1, base.shape), 0, 255).astype("uint8")).save(RES / "wall_stars.jpg", quality=88)
    sky = Image.new("L", (W * 2, DESK * 2))
    d = ImageDraw.Draw(sky)
    for i in range(2600):
        x, y = r.uniform(0, W), r.uniform(0, DESK)
        if i > 1300 and r.rand() > band[int(y), int(x)]:
            continue
        size = r.choice([1.0, 1.4, 2.0, 3.0], p=[.62, .26, .10, .02])
        d.ellipse((2 * (x - size), 2 * (y - size), 2 * (x + size), 2 * (y + size)), fill=int(r.uniform(90, 255)))
    sky = np.asarray(sky.resize((W, DESK), Image.LANCZOS), np.float32) / 255
    glow = np.clip(sky[..., None] * np.array((1, .98, .94)) + milk[..., None] * np.array((.30, .32, .42)), 0, 1)
    Image.fromarray((glow * 255).astype("uint8")).save(RES / "wall_starsGlow.jpg", quality=90)


if __name__ == "__main__":
    if season.SEASON:
        rooms(f"studio_season_{season.SEASON}_", TOP)
        sys.exit()

    def once_more(name):
        return subprocess.run([sys.executable, __file__], env={**os.environ, "SEASON": name}).returncode

    with ThreadPoolExecutor(3) as pool:
        jobs = [pool.submit(once_more, name) for name in ("spring", "summer", "monsoon", "autumn", "winter")]
        rooms("studio_", H)
        light()
        things()
        stars()
        if any(job.result() for job in jobs):
            sys.exit("a season failed")
    small_picture("study", "", (1, 1, 1))
    small_picture("studio", "studio_", (.19, .19, .19), reach=(.95, .68, .29), frame=lambda grey: grey * .42, cork=(.74, .66, .55))
    print("done")
