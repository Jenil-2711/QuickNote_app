#!/usr/bin/env python3
"""Renders every visual asset of the virtual study room from scratch (no photos, no downloads).

Usage:  python3 scripts/generate_assets.py
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/room.jpg      the empty room, evenly lit (shelves, ivy, desk)
        Sources/CozyQuickNoteDesk/Resources/board.jpg     the cork board in its wooden frame
        Sources/CozyQuickNoteDesk/Resources/room_window.jpg, window_glass.png   the room with a window: black where the
                                                          view is seen, and how much of the view is seen there
        Sources/CozyQuickNoteDesk/Resources/room_open.jpg, wall_free.png        the same without any wall
        Sources/CozyQuickNoteDesk/Resources/item_*.png    each thing on the desk, on its own, so it can be placed freely
        Sources/CozyQuickNoteDesk/Resources/light_*.jpg   how far each light reaches: white is bright, black is none.
                                                          The app colours these and lays them over the room.
        Sources/CozyQuickNoteDesk/Resources/wood.jpg      wood texture for bars and frames in the UI
        Sources/CozyQuickNoteDesk/Resources/paper.jpg     paper texture for cards and sticky notes
        Sources/CozyQuickNoteDesk/Views/Room/RoomLayout.swift       where the cork board and the desk items are
        Sources/CozyQuickNoteDesk/Views/Room/FairyLightPoints.swift where the bulbs are (for the twinkle)
"""
import math
import os
import random
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio_lib import *  # noqa: E402,F401,F403
import season_lib as season  # noqa: E402

if season.SEASON:
    ivy_strand = season.ivy_strand

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "Sources/CozyQuickNoteDesk/Resources"
ROOM_DIR = ROOT / "Sources/CozyQuickNoteDesk/Views/Room"
if "ROOM_OUT" in os.environ:                    # for generate_seasons.py
    RES = ROOM_DIR = Path(os.environ["ROOM_OUT"])
RES.mkdir(parents=True, exist_ok=True)
ROOM_DIR.mkdir(parents=True, exist_ok=True)

W, H = 2400, 1500
rnd = random.Random(11)

# cork area (inside the frame), in image pixels
CORK = (420, 330, 1980, 1110)
FRAME = 30
DESK_Y = 1165

# Photos and book titles are added by the app, behind the leaves and lights that hang in front of them. To
# find out what is in front, this script draws the room twice more with those areas plain white and plain
# black: whatever does not change between the two is in front.
PROBE = os.environ.get("ROOM_PROBE")            # "255" or "0" in those two extra runs
# More runs do the same with the whole wall: "window" for a window in place of it, "wall" for other walls.
GLASS = os.environ.get("ROOM_GLASS")


def changeable(corners):
    """Marks an area that the app will fill (only in the extra runs)."""
    if PROBE is not None and not GLASS:
        ImageDraw.Draw(C).polygon(corners, fill=(int(PROBE),) * 3 + (255,))


def picture_frame(sheet, angle, x, y):
    """Hangs a frame; returns its opening inside the wood: (middle x, middle y, width, height, angle)."""
    turned = sheet.rotate(angle, Image.BICUBIC, expand=True)
    put(C, turned, (x, y), shadow=(6, 8, 10, 0.5))
    wood_width = max(8, sheet.width // 14)
    mx, my = x + turned.width / 2, y + turned.height / 2
    w, h = sheet.width - 2 * wood_width, sheet.height - 2 * wood_width
    a = math.radians(-angle)
    changeable([(mx + u * w / 2 * math.cos(a) - v * h / 2 * math.sin(a), my + u * w / 2 * math.sin(a) + v * h / 2 * math.cos(a))
                for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    return mx, my, w, h, -angle


C = plaster(W, H).convert("RGBA")

# soft light from the middle top
glow(C, 1200, 280, 1100, (60, 44, 20), 0.9)

if GLASS:
    plain = C.crop((0, 838, 404, DESK_Y))
    ImageDraw.Draw(C).rectangle((0, 0, W, DESK_Y), fill=(int(PROBE),) * 3 + (255,))
if GLASS == "window":
    # Glass from the ceiling to the desk, wooden posts, and a piece of wall for the light switches.
    posts = wood(W, DESK_Y, seed=21, base=(112, 76, 48), ring=14).convert("RGBA")
    for area in [(0, 0, 24, DESK_Y), (392, 0, 416, DESK_Y), (1188, 0, 1212, DESK_Y), (2008, 0, 2032, DESK_Y), (W - 24, 0, W, DESK_Y),
                 (0, 0, W, 22), (0, DESK_Y - 34, W, DESK_Y), (0, 826, 404, 842)]:
        C.paste(posts.crop(area), area[:2])
    C.paste(plain, (0, 838))

# Each desk item is drawn on its own clear sheet. ITEMS keeps (name, sheet, scale, where its foot stands).
ITEMS = []


def sheet():
    return rgba(W, H)


def item(name, layer, scale, foot):
    """foot = (x, y) of the bottom centre of the item in the room, in room pixels."""
    ITEMS.append((name, layer, scale, foot))

# ------------------------------------------------------------ desk surface
desk = wood(W, H - DESK_Y, seed=4, base=(168, 118, 74), plank=118, ring=40).convert("RGBA")
C.alpha_composite(desk, (0, DESK_Y))
# contact shadow where the wall meets the desk, and a lit front
ao = gradient_rect(W, 46, (0, 0, 0), (0, 0, 0)).convert("RGBA")
a = np.linspace(150, 0, 46, dtype=np.float32)[:, None] * np.ones((1, W), np.float32)
ao.putalpha(Image.fromarray(a.astype(np.uint8)))
C.alpha_composite(ao, (0, DESK_Y))
d = ImageDraw.Draw(C)
d.line([(0, DESK_Y), (W, DESK_Y)], fill=(70, 44, 24, 255), width=3)

# ------------------------------------------------------------ ivy behind everything
for x, ln in [(40, 640), (140, 420), (250, 760), (350, 380), (2060, 420), (2160, 700),
              (2270, 460), (2350, 800), (30, 300), (200, 560), (300, 250), (2110, 330), (2320, 380),
              (470, 230), (610, 190), (760, 250), (900, 150), (1050, 230), (1200, 170), (1350, 240),
              (1500, 170), (1650, 230), (1800, 210), (1930, 250)]:
    ivy_strand(C, x, -20, ln, rnd, size=52, sway=24)

# ------------------------------------------------------------ cork board with wooden frame
bx0, by0, bx1, by1 = CORK
frame_img = wood(bx1 - bx0 + FRAME * 2, by1 - by0 + FRAME * 2, seed=8, base=(150, 104, 64), ring=18).convert("RGBA")
WALL = C.copy()                    # the board is a picture of its own: the app lays it in front of the room
C.alpha_composite(frame_img, (bx0 - FRAME, by0 - FRAME))
cork_img = cork(bx1 - bx0, by1 - by0).convert("RGBA")
# inner shadow from the frame (light comes from upper left)
ia = np.zeros((by1 - by0, bx1 - bx0), np.float32)
yy, xx = np.mgrid[0:ia.shape[0], 0:ia.shape[1]].astype(np.float32)
ia += np.clip(1 - xx / 26, 0, 1) * 0.55 + np.clip(1 - yy / 30, 0, 1) * 0.65
ia += np.clip(1 - (ia.shape[1] - xx) / 14, 0, 1) * 0.18 + np.clip(1 - (ia.shape[0] - yy) / 14, 0, 1) * 0.15
inner = Image.new("RGBA", cork_img.size, (30, 16, 6, 0))
inner.putalpha(Image.fromarray((np.clip(ia, 0, 1) * 170).astype(np.uint8)))
cork_img.alpha_composite(inner)
C.alpha_composite(cork_img, (bx0, by0))
d = ImageDraw.Draw(C)
d.rectangle((bx0 - FRAME, by0 - FRAME, bx1 + FRAME, by1 + FRAME), outline=(52, 32, 16, 255), width=3)
d.rectangle((bx0 - 1, by0 - 1, bx1 + 1, by1 + 1), outline=(60, 36, 18, 255), width=2)

BOARD_FRAME = (bx0 - FRAME, by0 - FRAME, bx1 - bx0 + 2 * FRAME, by1 - by0 + 2 * FRAME)
BOARD = C.crop((BOARD_FRAME[0], BOARD_FRAME[1], BOARD_FRAME[0] + BOARD_FRAME[2], BOARD_FRAME[1] + BOARD_FRAME[3]))
C.paste(WALL)


# ------------------------------------------------------------ shelves
def shelf(x0, x1, y):
    w = x1 - x0
    top = wood(w, 16, seed=rnd.randint(0, 99), base=(206, 160, 110), ring=7).convert("RGBA")
    front = wood(w, 26, seed=rnd.randint(0, 99), base=(176, 128, 82), ring=9).convert("RGBA")
    lay = rgba(w, 42)
    lay.alpha_composite(top, (0, 0))
    lay.alpha_composite(front, (0, 16))
    ImageDraw.Draw(lay).line([(0, 16), (w, 16)], fill=(70, 44, 24, 255), width=2)
    put(C, lay, (x0, y - 16), shadow=(0, 26, 22, 0.5))


shelf(24, 392, 470)
shelf(24, 392, 800)
shelf(2008, 2376, 440)
shelf(2008, 2376, 780)

# left shelf 1: trailing pothos + stacked books
put(C, pot(112, 92, (236, 231, 220)), (70, 470 - 92 - 8), shadow=(5, 6, 8, 0.5))
cluster(C, 126, 392, 26, 70, 62, "pothos", rnd, tones=("deep", "mid", "mid", "fresh"))
ivy_strand(C, 90, 440, 150, rnd, size=44, sway=10)
y = flat_books(C, 250, 470 - 6, rnd, n=3, w=118)
unseen = rgba(W, H)                             # a season brings its own plant; the random numbers stay in step
put(C if not season.SEASON or season.NEEDS_POT else unseen, pot(54, 46, (206, 150, 120)), (292, y - 52), shadow=(3, 4, 5, 0.5))
cluster(unseen if season.SEASON else C, 319, y - 40, 9, 60, 26, "round", rnd, tones=("mid", "fresh"))
if season.SEASON:
    season.small_plant(C, 319, y - 44 if season.NEEDS_POT else y - 5, 30)

# left shelf 2: framed print + succulent
fr = frame(150, 196, rnd)
OPENINGS = [picture_frame(fr, 2, 46, 800 - 196 - 4)]
put(C, pot(72, 60, (232, 226, 214)), (232, 800 - 60 - 8), shadow=(4, 5, 6, 0.5))
cluster(C, 268, 800 - 62, 12, 70, 32, "round", rnd, tones=("mid", "fresh"))
put(C, pot(54, 46, (190, 120, 92)), (320, 800 - 46 - 8), shadow=(3, 4, 5, 0.5))
cluster(C, 347, 800 - 48, 8, 60, 22, "narrow", rnd, tones=("mid", "fresh"))

# right shelf 1: row of books + small plant
book_row(rgba(W, H), 2030, 440 - 4, 11, rnd, max_w=230, hmin=130, hmax=190)      # not seen; keeps the rest as it was
BOOKS = []
own = random.Random(3)
bx = 2022
for color, bh in [((128, 72, 52), 176), ((222, 208, 180), 160), ((64, 92, 80), 190), ((184, 142, 66), 168),
                  ((56, 68, 98), 182), ((160, 108, 100), 156), ((92, 66, 54), 174)]:
    spine = book(38, bh, color, own, label=False)
    sd = ImageDraw.Draw(spine)
    band = tuple(min(255, int(c * 1.35 + 24)) for c in color)
    for by in (8, 12, bh - 14, bh - 10):
        sd.line([(2, by), (35, by)], fill=band + (255,), width=2)
    put(C, spine, (bx, 436 - bh), shadow=(3, 2, 4, 0.5))
    changeable([(bx, 436 - bh), (bx + 38, 436 - bh), (bx + 38, 436), (bx, 436)])
    BOOKS.append((bx, 436 - bh, 38, bh, sum(color) > 420))
    bx += 39
put(C, pot(78, 66, (236, 231, 220)), (2292, 440 - 66 - 8), shadow=(4, 5, 7, 0.5))
cluster(C, 2331, 440 - 66, 14, 70, 36, "pothos", rnd)

# right shelf 2: glowing lantern + framed print
lantern = rgba(90, 130)
ld = ImageDraw.Draw(lantern)
ld.rectangle((12, 20, 78, 122), fill=(255, 224, 150, 235), outline=(64, 46, 30, 255), width=4)
ld.polygon([(8, 22), (82, 22), (62, 2), (28, 2)], fill=(64, 46, 30, 255))
ld.line([(45, 20), (45, 122)], fill=(64, 46, 30, 255), width=2)
ld.rectangle((10, 120, 80, 128), fill=(64, 46, 30, 255))
put(C, lantern, (2040, 780 - 130 - 6), shadow=(4, 5, 6, 0.5))
fr2 = frame(138, 176, rnd)
OPENINGS.append(picture_frame(fr2, -2, 2180, 780 - 176 - 4))
put(C, pot(54, 46, (206, 150, 120)), (2330, 780 - 46 - 8), shadow=(3, 4, 5, 0.5))
cluster(C, 2357, 780 - 48, 8, 60, 22, "round", rnd, tones=("mid", "fresh"))

# ------------------------------------------------------------ desk props
# lamp (left)
lamp = rgba(560, 460)
ld = ImageDraw.Draw(lamp)
base_pt, joint, pivot = (110, 400), (215, 170), (350, 90)
ld.ellipse((20, 372, 200, 424), fill=(220, 216, 206, 255), outline=(120, 114, 104, 255), width=3)
ld.ellipse((50, 360, 170, 396), fill=(238, 234, 224, 255))
for p0, p1 in ((base_pt, joint), (joint, pivot)):
    ld.line([p0, p1], fill=(120, 114, 104, 255), width=16)
    ld.line([p0, p1], fill=(236, 232, 222, 255), width=11)
    ld.line([(p0[0] - 3, p0[1]), (p1[0] - 3, p1[1])], fill=(255, 255, 250, 255), width=3)
ld.ellipse((joint[0] - 12, joint[1] - 12, joint[0] + 12, joint[1] + 12), fill=(150, 144, 134, 255))
head = rgba(190, 170)
hd = ImageDraw.Draw(head)
shade_poly = [(70, 14), (120, 14), (176, 134), (14, 134)]
cone = gradient_rect(190, 170, (252, 250, 244), (150, 146, 136)).convert("RGBA")
cm = Image.new("L", (190, 170), 0)
ImageDraw.Draw(cm).polygon(shade_poly, fill=255)
cone.putalpha(cm)
head.alpha_composite(cone)
hd.ellipse((14, 120, 176, 150), fill=(255, 232, 168, 255), outline=(170, 132, 70, 255))
hd.ellipse((38, 126, 152, 146), fill=(255, 246, 214, 255))
hd.line([(70, 14), (14, 134)], fill=(120, 114, 104, 255), width=2)
hd.line([(120, 14), (176, 134)], fill=(120, 114, 104, 255), width=2)
hd.ellipse((78, 4, 112, 22), fill=(176, 170, 160, 255))
head = head.rotate(32, Image.BICUBIC, expand=True)
lamp.alpha_composite(head, (pivot[0] - 75, pivot[1] - 40))
L = sheet()
put(L, lamp, (90, 930), shadow=(10, 14, 14, 0.5))
item("lamp", L, 0.72, (196, 1318))

# pencil cup + pencils
cx, cy = 700, 1300
pens = [((220, 90, 80), -14), ((236, 196, 70), -4), ((90, 140, 110), 8), ((70, 90, 150), 16), ((240, 240, 230), -22),
        ((196, 120, 150), 3)]
pl = rgba(260, 260)
pd = ImageDraw.Draw(pl)
for col, ang in pens:
    a = math.radians(ang - 90)
    L = rnd.randint(96, 132)
    x0, y0 = 130, 200
    x1, y1 = x0 + math.cos(a) * L, y0 + math.sin(a) * L
    pd.line([(x0, y0), (x1, y1)], fill=col + (255,), width=8)
    pd.line([(x0 - 2, y0), (x1 - 2, y1)], fill=tuple(min(255, c + 40) for c in col) + (255,), width=2)
    tx, ty = x1 + math.cos(a) * 14, y1 + math.sin(a) * 14
    pd.polygon([(x1 + math.cos(a + 1.57) * 4, y1 + math.sin(a + 1.57) * 4),
                (x1 + math.cos(a - 1.57) * 4, y1 + math.sin(a - 1.57) * 4), (tx, ty)], fill=(222, 186, 140, 255))
L = sheet()
put(L, pl, (cx - 130, cy - 200 + 12), shadow=(4, 6, 6, 0.4))
put(L, pot(100, 124, (226, 218, 202), taper=0.94), (cx - 50, cy - 40), shadow=(8, 10, 12, 0.5))
item("pencils", L, 0.95, (1590, 1362))

# mug
mug = rgba(150, 110)
md = ImageDraw.Draw(mug)
md.ellipse((98, 18, 142, 78), outline=(206, 150, 140, 255), width=11)
mug.alpha_composite(pot(96, 88, (218, 168, 158), taper=0.97), (0, 10))
L = sheet()
put(L, mug, (830, 1300 - 78), shadow=(8, 10, 10, 0.5))
item("mug", L, 1.0, (1722, 1366))

# books + small succulent on the right of the desk
L = sheet()
y = flat_books(L, 1700, 1325, rnd, n=3, w=210)
usual = L.copy() if season.SEASON else L
put(usual, pot(70, 58, (232, 226, 214)), (1745, y - 60), shadow=(4, 5, 6, 0.5))
cluster(usual, 1780, y - 52, 12, 70, 34, "round", rnd, tones=("mid", "fresh"))
if season.SEASON:
    if season.NEEDS_POT:
        put(L, pot(70, 58, (232, 226, 214)), (1745, y - 60), shadow=(4, 5, 6, 0.5))
    season.small_plant(L, 1780, y - 56 if season.NEEDS_POT else y - 2, 42)
item("books", L, 1.0, (1965, 1360))
BOOKS_BOX = usual.getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()

# notebook + pen in front
nb = rgba(560, 170)
nd = ImageDraw.Draw(nb)
nd.rounded_rectangle((0, 0, 559, 169), radius=10, fill=(206, 164, 154, 255), outline=(120, 88, 80, 255), width=3)
nd.rectangle((24, 22, 538, 146), fill=(232, 192, 182, 255), outline=(180, 140, 130, 255))
for i in range(11):
    nd.ellipse((8, 14 + i * 14, 24, 28 + i * 14), fill=(70, 62, 56, 255))
for i in range(4):
    nd.line([(70, 52 + i * 26), (500, 52 + i * 26)], fill=(206, 168, 158, 255), width=2)
L = sheet()
put(L, nb, (1030, 1218), shadow=(8, 12, 14, 0.5))
item("notebook", L, 0.92, (1080, 1436))
pen = rgba(260, 24)
pnd = ImageDraw.Draw(pen)
pnd.rounded_rectangle((0, 4, 250, 18), radius=6, fill=(46, 46, 52, 255))
pnd.line([(10, 8), (240, 8)], fill=(120, 120, 130, 255), width=2)
pnd.polygon([(250, 6), (260, 11), (250, 16)], fill=(200, 200, 205, 255))
L = sheet()
put(L, pen.rotate(82, Image.BICUBIC, expand=True), (1620, 1200), shadow=(5, 7, 6, 0.5))
item("pen", L, 0.85, (1400, 1440))

# remote control for the lights
rc = rgba(200, 330)
rd = ImageDraw.Draw(rc)
rd.rounded_rectangle((0, 0, 199, 329), radius=46, fill=(232, 226, 212, 255), outline=(150, 138, 118, 255), width=6)
rd.rounded_rectangle((14, 14, 185, 315), radius=36, fill=(246, 241, 229, 255))
rd.ellipse((78, 30, 122, 74), fill=(196, 92, 72, 255), outline=(140, 60, 46, 255), width=3)
for i, col in enumerate([(255, 214, 140), (246, 246, 250), (232, 84, 76), (240, 150, 62), (96, 180, 96), (84, 140, 224),
                         (150, 106, 214), (240, 130, 176), (90, 200, 200)]):
    bx, by = 34 + (i % 3) * 48, 98 + (i // 3) * 48
    rd.ellipse((bx, by, bx + 36, by + 36), fill=col + (255,), outline=(150, 138, 118, 255), width=3)
rd.rounded_rectangle((40, 256, 160, 292), radius=18, fill=(214, 204, 184, 255), outline=(150, 138, 118, 255), width=3)
rc = rc.resize((100, 165), Image.LANCZOS)
rc = rc.resize((100, 104), Image.LANCZOS)      # lying on the desk
L = sheet()
put(L, rc, (1500, 1200), shadow=(4, 6, 6, 0.5))
item("remote", L, 1.0, (560, 1366))

# a small clock for the focus timer; the app draws the time that is left on its face
ZOOM = 4                                       # drawn larger, so that its edges are smooth
CLOCK_W, CLOCK_H, FACE = 124, 132, (62, 58, 45)                                                   # face: middle and radius
ck = rgba(CLOCK_W * ZOOM, CLOCK_H * ZOOM)
kd = ImageDraw.Draw(ck)
kx, ky, kr = FACE[0] * ZOOM, FACE[1] * ZOOM, 54 * ZOOM
for side in (-1, 1):
    kd.polygon([(kx + side * a * ZOOM, b * ZOOM) for a, b in ((26, 98), (38, 92), (46, 129), (38, 129))], fill=(112, 72, 44, 255))
body = np.asarray(wood(2 * kr, 2 * kr, seed=8, base=(156, 106, 66), ring=26).convert("RGB"), np.float32)
body = body * (1.14 - 0.5 * np.abs(np.linspace(-1, 1, 2 * kr))[None, :, None] ** 2.2)                # rounder: darker at the sides
rim = Image.new("L", (2 * kr, 2 * kr), 0)
ImageDraw.Draw(rim).ellipse((0, 0, 2 * kr - 1, 2 * kr - 1), fill=255)
ck.paste(Image.fromarray(np.clip(body, 0, 255).astype(np.uint8)), (kx - kr, ky - kr), rim)
kq = FACE[2] * ZOOM
kd.ellipse((kx - kq, ky - kq, kx + kq, ky + kq), fill=(248, 241, 225, 255), outline=(96, 62, 38, 255), width=ZOOM)
for k in range(12):
    ka, inner = math.radians(30 * k), kq - (10 if k % 3 == 0 else 7) * ZOOM
    kd.line([(kx + math.sin(ka) * q, ky - math.cos(ka) * q) for q in (kq - 4 * ZOOM, inner)], fill=(84, 60, 40, 255), width=(2 if k % 3 == 0 else 1) * ZOOM)
L = sheet()
put(L, ck.resize((CLOCK_W, CLOCK_H), Image.LANCZOS), (1500, 900), shadow=(4, 6, 6, 0.5))
clock_box = L.getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()
item("clock", L, 1.0, (712, 1392))

# tall plant (right)
L = sheet()
put(L, pot(160, 130, (186, 116, 84), taper=0.80), (1160, 1250),        # drawn mid-sheet so no leaf is cut off
    shadow=(10, 12, 14, 0.5))
for (px, py, sz, n) in [(1238, 1262, 84, 26), (1225, 1120, 82, 22), (1255, 990, 76, 18), (1236, 880, 68, 14)]:
    cluster(L, px, py, n, 58, sz, "narrow", rnd, tones=("deep", "mid", "mid", "fresh"))
item("plant", L, 0.70, (2226, 1372))

# ------------------------------------------------------------ fairy lights
bulbs = []
for p0, p1, sag in [((-40, 52), (600, 70), 50), ((600, 70), (1200, 58), 66), ((1200, 58), (1800, 70), 66),
                    ((1800, 70), (2440, 50), 50)]:
    bulbs += fairy_string(C, p0, p1, sag, rnd)
for x0v, x1v, yend in [(26, 30, 880), (290, 280, 760), (2013, 2015, 820), (2381, 2378, 900)]:      # beside the photos and books
    bulbs += fairy_string(C, (x0v, 60), (x1v, yend), 8, rnd, spacing=44)
d = ImageDraw.Draw(C)
for (x, y) in bulbs:
    d.ellipse((x - 5, y - 5, x + 5, y + 7), fill=(255, 246, 214, 255))

if PROBE is not None:
    np.save(os.environ["ROOM_PROBE_FILE"], np.asarray(C.convert("RGB")))
    sys.exit()

# ------------------------------------------------------------ grading
WARM = np.array([1.03, 0.995, 0.93], np.float32)


def grade(rgb, grain):
    rgb = rgb * WARM
    rgb += np.random.RandomState(5).normal(0, grain, rgb.shape[:2] + (1,))      # film grain
    return np.clip(rgb, 0, 255).astype(np.uint8)


room = Image.fromarray(grade(np.asarray(C.convert("RGB")).astype(np.float32), 2.4), "RGB")
room = room.filter(ImageFilter.GaussianBlur(0.6))
room.save(RES / "room.jpg", quality=90)
board = Image.fromarray(grade(np.asarray(BOARD.convert("RGB")).astype(np.float32), 2.4), "RGB")
board.filter(ImageFilter.GaussianBlur(0.6)).save(RES / "board.jpg", quality=90)

# ------------------------------------------------------------ what hangs in front of the photos and the books
with tempfile.TemporaryDirectory() as folder:
    runs = [(value, glass, str(Path(folder) / f"{value}{glass}.npy")) for glass in ("", "window", "wall") for value in ("255", "0")]
    jobs = [subprocess.Popen([sys.executable, __file__], env={**os.environ, "ROOM_PROBE": value, "ROOM_PROBE_FILE": file,
                                                              **({"ROOM_GLASS": glass} if glass else {})})
            for value, glass, file in runs]
    if any(job.wait() for job in jobs):
        sys.exit("an extra run failed")
    on_white, on_black, *open_runs = (np.load(file).astype(np.float32) for _, _, file in runs)
cover = 1 - np.clip((on_white - on_black).mean(-1) / 255, 0, 1)

# The room with a window: everything as it is in front of black glass, and how much of the glass is free.
# The same without a wall, so that another one can be put there.
for name, mask, white, black in [("room_window", "window_glass", *open_runs[:2]), ("room_open", "wall_free", *open_runs[2:])]:
    Image.fromarray(grade(black, 1.2), "RGB").filter(ImageFilter.GaussianBlur(0.6)).save(RES / f"{name}.jpg", quality=90)
    free = (np.clip((white - black).mean(-1) / 255, 0, 1) * 255).astype(np.uint8)[:DESK_Y]
    Image.merge("LA", (Image.new("L", (W, DESK_Y), 255), Image.fromarray(free))).save(RES / f"{mask}.png", optimize=True)
# Above a book there is wall or window: nothing to lay over it.
behind = np.ones_like(cover, bool)
for x, y, w, h, _ in BOOKS:
    behind[y:y + h, x:x + w] = False
top = min(b[1] for b in BOOKS)
cover[top:436, BOOKS[0][0]:BOOKS[-1][0] + 38][behind[top:436, BOOKS[0][0]:BOOKS[-1][0] + 38]] = 0
front = np.dstack([grade(on_black / np.maximum(cover, 0.02)[..., None], 0), (cover * 255).astype(np.uint8)])


def save_front(name, x0, y0, x1, y1):
    Image.fromarray(front[y0:y1, x0:x1], "RGBA").save(RES / f"front_{name}.png", optimize=True)
    return x0, y0, x1 - x0, y1 - y0


FRONTS = []
for i, (mx, my, w, h, angle) in enumerate(OPENINGS):
    FRONTS.append(save_front(f"photo{i + 1}", int(mx - w / 2 - 6), int(my - h / 2 - 6), int(mx + w / 2 + 6), int(my + h / 2 + 6)))
FRONTS.append(save_front("books", BOOKS[0][0], min(b[1] for b in BOOKS), BOOKS[-1][0] + 38, 436))

# ------------------------------------------------------------ desk items
placed = []
for name, layer, scale, (fx, fy) in ITEMS:
    box = layer.getchannel("A").point(lambda v: 255 if v > 2 else 0).getbbox()
    if name == "books":
        # As wide and with the same foot in every season, so that it stands in the same place; only the height differs.
        box = (BOOKS_BOX[0], min(box[1], BOOKS_BOX[1]) if season.SEASON else BOOKS_BOX[1], BOOKS_BOX[2], BOOKS_BOX[3])
    layer = layer.crop(box)
    layer = layer.resize((round(layer.width * scale), round(layer.height * scale)), Image.LANCZOS)
    alpha = layer.getchannel("A")
    layer = Image.fromarray(grade(np.asarray(layer.convert("RGB")).astype(np.float32), 0), "RGB").convert("RGBA")
    layer.putalpha(alpha)
    layer.save(RES / f"item_{name}.png", optimize=True)
    placed.append((name, fx - layer.width / 2, fy - layer.height, layer.width, layer.height))

# ------------------------------------------------------------ light maps (a quarter of the size: light is soft)
LW, LH = W // 4, H // 4
yy, xx = (np.mgrid[0:LH, 0:LW].astype(np.float32) + 0.5) * 4


def save_light(name, value):
    Image.fromarray((np.clip(value, 0, 1) * 255).astype(np.uint8), "L").convert("RGB").save(
        RES / f"light_{name}.jpg", quality=94)


# daylight: even, falling off softly toward the corners
dd = np.sqrt(((xx - W / 2) / (W / 2)) ** 2 + ((yy - H * 0.46) / (H / 2)) ** 2)
save_light("ambient", 1.0 - 0.36 * np.clip(dd - 0.35, 0, 1.2) ** 1.5)

# the lamp: a pool on the desk under the shade, and a wide soft reach into the room
# The lamp can be moved, so its map is twice the size of the room, with the light in the middle.
lx, ly = 372, 1150
dy, dx = (np.mgrid[0:LH, 0:LW].astype(np.float32) + 0.5) * 8
dx, dy = dx - W, dy - H
pool = np.exp(-(((dx - 40) / 330) ** 2 + ((dy - 110) / 150) ** 2))
near = np.exp(-((dx / 300) ** 2 + (dy / 260) ** 2))
wide = 1 / (1 + ((dx / 900) ** 2 + (dy / 620) ** 2)) ** 2
save_light("lamp", 0.55 * pool + 0.40 * near + 0.42 * wide)

# the string of bulbs: bright close to every bulb, and everything in reach of any of them is lit a little
near, far = np.zeros((LH, LW), np.float32), np.zeros((LH, LW), np.float32)
for (x, y) in bulbs:
    r2 = (xx - x) ** 2 + (yy - y) ** 2
    near += np.exp(-r2 / (70.0 ** 2))
    far += 1 / (1 + r2 / (420.0 ** 2)) ** 1.5
save_light("bulbs", 0.55 * (1 - np.exp(-near * 0.55)) + 0.50 * far / far.max() + 0.14)

# ------------------------------------------------------------ UI textures
wood(1400, 260, seed=31, base=(104, 68, 40), ring=22, dark=0.38).save(RES / "wood.jpg", quality=90)
paper_tile(512).save(RES / "paper.jpg", quality=92)

# ------------------------------------------------------------ Swift constants
(x0, y0, x1, y1) = CORK


def area(box):
    x, y, w, h = box
    return f"CGRect(x: {x / W:.5f}, y: {y / H:.5f}, width: {w / W:.5f}, height: {h / H:.5f})"


photo_rows = ",\n".join(
    f"        (CGPoint(x: {mx / W:.5f}, y: {my / H:.5f}), CGSize(width: {w / W:.5f}, height: {h / H:.5f}), {angle:.1f},\n"
    f"         {area(FRONTS[i])})" for i, (mx, my, w, h, angle) in enumerate(OPENINGS))
book_rows = ",\n".join(f"        ({area(b[:4])}, {str(b[4]).lower()})" for b in BOOKS)
lamp = next(p for p in placed if p[0] == "lamp")
item_rows = ",\n".join(
    f"        (.{n}, CGRect(x: {ix / W:.5f}, y: {iy / H:.5f}, width: {iw / W:.5f}, height: {ih / H:.5f}))"
    for n, ix, iy, iw, ih in placed)
(ROOM_DIR / "RoomLayout.swift").write_text(f"""import CoreGraphics

/// Where things are inside room.jpg. Generated by scripts/generate_assets.py.
enum RoomLayout {{
    /// Size of room.jpg in pixels.
    static let imageSize = CGSize(width: {W}, height: {H})

    /// The cork board's writing surface, as fractions (0...1) of the room image.
    static let board = CGRect(x: {x0 / W:.5f}, y: {y0 / H:.5f}, width: {(x1 - x0) / W:.5f}, height: {(y1 - y0) / H:.5f})

    /// The board with its wooden frame (board.jpg).
    static let boardFrame = {area(BOARD_FRAME)}

    /// Width divided by height of the cork surface in pixels.
    static let boardAspect: Double = {(x1 - x0) / (y1 - y0):.5f}

    /// The openings of the two picture frames, as fractions of the room image. `angle` is in degrees,
    /// clockwise. front_photo1.png and front_photo2.png hang in front of them.
    static let photoFrames: [(middle: CGPoint, size: CGSize, angle: Double, front: CGRect)] = [
{photo_rows}
    ]

    /// The spines of the books on the shelf, and whether they need dark letters. front_books.png is in front.
    static let books: [(frame: CGRect, isLight: Bool)] = [
{book_rows}
    ]
    static let booksFront = {area(FRONTS[2])}

    /// Where each desk item stands at first, as fractions (0...1) of the room image. Farthest back first.
    static let items: [(item: DeskItem, frame: CGRect)] = [
{item_rows}
    ]

    static func frame(of item: DeskItem) -> CGRect {{
        if item == .cushion {{ return CatPlace.part(CatPlace.cushion) }}
        return items.first {{ $0.item == item }}?.frame ?? .zero
    }}

    /// Points on the lamp, as fractions (0...1) of its own frame: the middle of its shade, and the middle
    /// of light_lamp.jpg, which is twice as wide and high as the room.
    static let clockFace = CGPoint(x: {(1500 + FACE[0] - clock_box[0]) / (clock_box[2] - clock_box[0]):.5f}, y: {(900 + FACE[1] - clock_box[1]) / (clock_box[3] - clock_box[1]):.5f})
    static let clockRadius = {FACE[2] / (clock_box[2] - clock_box[0]):.5f}
    static let lampShade = CGPoint(x: {(322 - lamp[1]) / lamp[3]:.5f}, y: {(1136 - lamp[2]) / lamp[4]:.5f})
    static let lampLight = CGPoint(x: {(lx - lamp[1]) / lamp[3]:.5f}, y: {(ly - lamp[2]) / lamp[4]:.5f})

    /// The desk begins here, from the top of the room image.
    static let deskTop = {DESK_Y / H:.5f}

    /// The candle stands in the lantern on the right shelf: the lantern, and the foot of the candle.
    static let lantern = {area((2040, 644, 90, 130))}
    static let candleFoot = CGPoint(x: {2085 / W:.5f}, y: {764 / H:.5f})

    /// The window ends here above the desk, and leaves this piece of wall for the switches.
    static let windowWall = CGRect(x: 0, y: {826 / H:.5f}, width: {416 / W:.5f}, height: {(DESK_Y - 826) / H:.5f})

    /// The free spot on the wall where the app draws the light switches.
    static let switchboard = CGRect(x: {160 / W:.5f}, y: {872 / H:.5f}, width: {190 / W:.5f}, height: {116 / H:.5f})
}}

/// The things on the desk. The picture of each is Resources/item_<name>.png.
enum DeskItem: String, CaseIterable {{
    case {", ".join(n for n, *_ in placed)}
    /// Only when there is a kitten (item_cushion.png is made by scripts/generate_cat.py).
    case cushion
}}
""")
pts = [(x / W, y / H) for x, y in bulbs if 0.005 < x / W < 0.995]
rows = ",\n".join(f"        ({px:.4f}, {py:.4f})" for px, py in pts)
(ROOM_DIR / "FairyLightPoints.swift").write_text(f"""/// Positions of the fairy-light bulbs in room.jpg, as fractions (0...1) of the image.
/// Generated by scripts/generate_assets.py.
enum FairyLightPoints {{
    static let all: [(x: Double, y: Double)] = [
{rows}
    ]
}}
""")
print("done", room.size, len(pts), "bulbs")
