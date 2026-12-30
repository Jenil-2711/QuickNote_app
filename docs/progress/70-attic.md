# 70. The Attic

**Kind:** Feature

## Goal
A hidden, warm room under the roof.

## How it works
- Choose it for a new room, or in **Settings > Room and light**. A room that still has its plain wall begins with the mountains outside; a view or wall you chose yourself stays.
- The window is small and round. Every view and all weather can be seen through it, and most of the wall stays wood. This is the calmest way to have a view.
- **Shutters closed** closes it. With another wall, such as brick or stars, the roof and the posts stay and the window goes.
- The string of lights follows the beams, in the colour of the remote. It is one light: it can blink, flash and flow, but single bulbs do not twinkle.
- There is no ivy, so the seasons do not change it.

## How it is made
`scripts/generate_attic.py` paints the room with the tools of `generate_studio.py`.

## How it was checked
The tests that go through all looks include this one. A new one checks that the view stays inside the round window, and that the shutters close it.
