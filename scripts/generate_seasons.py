#!/usr/bin/env python3
"""Draws the room once more for each season, and keeps only what is different.

Usage:  python3 scripts/generate_seasons.py          (after generate_assets.py; takes about a minute)
Needs:  pip install pillow numpy
Output: Sources/CozyQuickNoteDesk/Resources/season_<name>_<picture>   the upper part of room.jpg, room_window.jpg,
                                                                       room_open.jpg, window_glass.png and wall_free.png,
                                                                       the front_*.png, and item_books.png
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
RES = HERE.parent / "Sources/CozyQuickNoteDesk/Resources"
SEASONS = ["spring", "summer", "monsoon", "autumn", "winter"]
TOP = 860                                          # nothing below this line changes on the wall


def keep(season, folder):
    for name in ("room", "room_window", "room_open"):
        Image.open(folder / f"{name}.jpg").crop((0, 0, 2400, TOP)).save(RES / f"season_{season}_{name}.jpg", quality=88)
    for name in ("window_glass", "wall_free"):
        Image.open(folder / f"{name}.png").crop((0, 0, 2400, TOP)).save(RES / f"season_{season}_{name}.png", optimize=True)
    for name in ("front_photo1", "front_photo2", "front_books", "item_books"):
        shutil.copy(folder / f"{name}.png", RES / f"season_{season}_{name}.png")


with tempfile.TemporaryDirectory() as place:
    for start in range(0, len(SEASONS), 3):
        jobs = []
        for season in SEASONS[start:start + 3]:
            folder = Path(place) / season
            folder.mkdir()
            jobs.append((season, folder, subprocess.Popen([sys.executable, str(HERE / "generate_assets.py")], stdout=subprocess.DEVNULL,
                                                          env={**os.environ, "SEASON": season, "ROOM_OUT": str(folder)})))
        for season, folder, job in jobs:
            if job.wait():
                sys.exit(f"{season} failed")
            keep(season, folder)
print(", ".join(SEASONS))
