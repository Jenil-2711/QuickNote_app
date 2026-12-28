# 68. The Old library

**Kind:** Feature

## Goal
A quiet room full of books, for reading and studying.

## How it works
- Choose it for a new room, or in **Settings > Room and light**.
- Its own wall is made of bookcases up to the ceiling, with a ladder on a brass rail. If you choose a view, tall panes with wooden bars take the place of the middle bookcases; a wall of brick, paper or stars stands behind the shelves.
- Six brass lights shine down over the books. They take the colour of the remote.
- The seven books on the upper right shelf still open your boards, and both frames still hold your photos.
- There is no ivy, so the seasons do not change it.

## How it is made
`scripts/generate_library.py` paints the room with the tools of `generate_studio.py`. The books on the wall have no titles, and they are always the same ones, so the wall stays calm.

## How it was checked
The tests that go through all looks now include this one: the size of every picture, and that no colour of light reaches its limit. New ones cover its names, its warm light at night, and that a window opens between the bookcases.
