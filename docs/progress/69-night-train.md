# 69. The Night train

**Kind:** Feature

## Goal
A small, warm place on the way to somewhere, for late evenings.

## How it works
- Choose it for a new room, or in **Settings > Room and light**. A room that still has its plain wall begins with the hills outside; a view or wall you chose yourself stays.
- The window with its brass frame and red curtains is always there. Every view and all weather can be seen through it.
- **Blind down** closes it, for when you want no view at all.
- Two wall lamps and a light along the ceiling take the colour of the remote.
- **The land stands still.** A moving one would distract from the notes and use the battery all the time.
- The seasons do not change the room. The hills outside turn white when you choose snow, as in every room.

## How it is made
`scripts/generate_train.py` paints the room with the tools of `generate_studio.py`.

## How it was checked
The tests that go through all looks include this one. A new one checks that window and curtains stay with every choice, and that the blind closes the view.
