#!/usr/bin/env python3
"""Paints the linen curtains in front of locked notes.

Two pictures of the same half: hanging wide, and pushed together with deep folds. The app squeezes both and fades
from the first to the second, so the folds close up while the curtain slides. The right half is the mirror image.

    python3 scripts/generate_curtains.py
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

W, H, TOP, FOLDS, LINEN = 700, 760, 22, 7, (214, 196, 164)
OUT = Path(__file__).resolve().parent.parent / "Sources/CozyQuickNoteDesk/Resources"


def curtain(tight):
    big = 2
    w, h = W * big, H * big
    x, y = np.arange(w)[None, :] / w, np.arange(h)[:, None] / h
    phase = x * FOLDS * 2 * np.pi + .35 * np.sin(y * 2.4 + x * 5) * (1 - tight)
    fold = np.cos(phase) * .72 + .28 * np.cos(phase * 2 + .8)
    light = fold * (12 + 30 * tight) * (.55 + .45 * y) - 12 * y
    colour = np.stack([np.clip(c + light * k, 0, 255) for c, k in zip(LINEN, (1, .98, .92))], -1)
    hem = h - 2 - (13 + 11 * tight) * (1 + np.cos(phase[-1:]))
    rows = np.arange(h)[:, None]
    colour[np.abs(rows - (hem - 52)) < 2.6] = (178, 156, 122)                 # the seam
    alpha = ((rows <= hem) & (rows >= TOP * big * .55)) * 255
    im = Image.fromarray(np.dstack([colour, alpha]).astype("uint8"), "RGBA")
    d = ImageDraw.Draw(im)
    for i in range(FOLDS + 1):                                                # the rings on the rod
        c = (i + .5) * w / (FOLDS + 1)
        d.ellipse((c - 9, 2, c + 9, TOP * big), outline=(196, 160, 96, 255), width=5)
    return im.resize((W, H), Image.LANCZOS)


for name, tight in (("curtain_wide", 0), ("curtain_folded", 1)):
    curtain(tight).save(OUT / f"{name}.png", optimize=True)
    print(name, (OUT / f"{name}.png").stat().st_size // 1000, "kB")
