# 35. Blink and chase

**Kind:** Feature

## Goal
The plan for the light remote had two modes that were still missing: a clear blink, and light that runs along the string.

## How it works
- **Blink** switches the lights, and their light in the whole room, clearly on and off with a short soft edge.
- **Chase** makes every eighth bulb bright, with a fading tail behind it, and lets the pattern run along the string. The light in the room stays calm.
- Both follow the speed slider. **Slow blink** stays as it was.

## Design choices
- At the quickest speed a blink takes 0.7 seconds. A test keeps every mode below three flashes a second, at any speed, because faster flashing can harm people who are sensitive to it.
- With Reduce Motion, in Low Power Mode or behind another app, the lights stay still, as in every other mode.
- Nothing is painted again while they run: the room fades between two finished pictures, and the bulbs only change their brightness.
- The test that measures processor use has to show a window. It now runs only on GitHub, so nothing pops up on your own screen.

## How it was checked
Unit tests cover the speed limit and that choices saved by earlier versions keep their meaning. The look needs checking on a Mac.

## What was learned
Read the plan again before calling something finished.
