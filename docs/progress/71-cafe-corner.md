# 71. The Café corner

**Kind:** Feature

## Goal
A table by the window of a small café, without its noise.

## How it works
- Choose it for a new room, or in **Settings > Room and light**. A room that still has its plain wall begins with the street outside; a view or wall you chose yourself stays.
- The new view, **Street**, is a row of old houses with small shops, by day, at sunset and at night. It can be chosen in every room. It is made for rain, and snow and fog work too.
- **Curtain drawn** closes the window.
- Three hanging lamps take the colour of the remote.
- There is no ivy, so the seasons do not change it.

## Kept quiet
The first drawing had a red and white awning and bright windows across the street, which drew the eye away from the notes. The awning is now sage and linen, fewer windows are lit, and nothing moves except the weather you choose.

## How it is made
`scripts/generate_cafe.py` paints the room and the street with the tools of `generate_studio.py`. The street does not show a real place.

## How it was checked
The tests that go through all looks include this one. New ones check that the street stays dark enough at night, that the curtain closes the window, and that every view has its symbol.
