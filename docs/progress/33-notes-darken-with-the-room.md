# 33. Notes darken with the room

**Kind:** Polish

## What happened
At night the room went dark but the notes stayed as bright as by day, so they glared.

## Cause
A choice in iteration 31: notes were left out of the light, to keep them readable.

## Fix
- Notes, their buttons, pins, the switches, the top bar, the Archive, the Trash and every small panel now share the light of the room. It works for every way the room gets dark: the clock, "Always night" and matching macOS.
- Notes darken less than the board, so they stay lighter than what is around them, and take on a little of the colour of the lights. Their ink darkens faster than the paper, which keeps the words clear. While the lights blink or flow, the notes keep one calm tone.
- The leaf, the search window and Settings darken when macOS is in Dark Mode, so nothing bright pops up at night.
- "Quiet by default" is now written in `docs/DESIGN.md`, as the measure for every new feature.

## How it was checked
Unit tests go through the whole day with every light colour and all six note colours: text on notes, small text on panels and the words on buttons always keep a contrast of at least 4.5 to 1, and notes stay lighter than the board. The look needs checking on a Mac.

## What was learned
Readable and bright are not the same: contrast can be kept while the light goes down.
