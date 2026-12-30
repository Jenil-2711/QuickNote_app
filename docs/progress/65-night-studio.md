# 65. A second room: the Night studio

**Kind:** Feature

## Goal
Another place for the same notes: dark, modern and quiet, with hidden light instead of ivy and bulbs everywhere.

## How it works
- Choose it in **Settings > Room and light** or in **Room > Look of This Room**. Notes, boards, photos and book titles stay the same.
- Light strips under the shelves, along the ceiling and behind the desk take the place of the string of bulbs. The light remote changes them: one room, any colour.
- Each room remembers its own arrangement of the desk.
- The season changes only the ivy here. The lamp is the one of the first room.
- Windows, weather, other walls, the kitten, the lock and the focus timer work in both rooms.
- New for both rooms: a wall of stars. It has a little light of its own, and more of it at night.

## How it is made
Everything stands exactly where it stands in the first room, so every button, the kitten and the curtains fit without a change. `RoomStyle` says which pictures belong to a room and how its light behaves; what a room does not have, it takes from the first one. A third room needs a set of pictures and a few lines.

`scripts/generate_studio.py` paints the pictures. The strips are painted twice, white and black: the difference shows exactly where leaves hang in front of them. The app then lays them over the finished room in the colour of the remote.

## Two things about light
- Many lights come together in this room. Where red reached its limit and green did not, warm light turned green. The pictures are now painted lighter and all light is taken back by the same amount, so no colour reaches its limit.
- A strip cannot twinkle or chase. Those two modes are not offered here; what you chose for the bulbs is kept for the first room.

## How it was checked
Tests compare the size of every picture with the first room, the colour of the light on the wall and behind the lamp, the frame of the board, the stars, the desk of each room, and that going back paints the first room exactly as before.
