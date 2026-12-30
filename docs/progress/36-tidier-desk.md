# 36. A tidier desk

**Kind:** Polish

## Goal
Everything on the desk stood in one long row. The plan asked for two tidy layouts to choose from.

## What changed
Two layouts were drawn next to each other and the author chose the second:
- the notebook lies straight in the middle, with its pen beside it
- the mug and the pencils stand together
- the books with the small plant stand at the right end, next to the tall plant
- the light remote lies alone near the lamp, where it is easy to find

The positions are in `scripts/generate_assets.py`, which draws the pictures again (so the shadows fit) and writes `RoomLayout.swift`. The remote is clicked at its new place without any other change.

## How it was checked
Unit tests check that every item is inside the room and that nothing covers the board. The look was compared as pictures first and needs a last check in the app.

## What was learned
Two pictures side by side settle a question of taste faster than a description.
