# 32. Lights that save energy

**Kind:** Performance fix

## What happened
The new room lights worked, but the app used far too much energy.

## Cause
While the lights moved, the whole room was built again 15 times a second: a large picture, eight desk items, three light maps and 130 glows, blended into each other over the full window. It also went on while another app was in front.

## Fix
- **Paint once.** `RoomRenderer` paints the room with its light into one finished picture, away from the main thread, and only when the light changes: when the room opens, when you switch something, and every five minutes while it is getting light or dark.
- **Move only what moves.** Each bulb is a small layer of its own, and Core Animation fades it at about 10 frames a second. A blink fades between two finished pictures. Colour flow paints 12 colours a round and fades from one to the next.
- **Rest when nobody is looking.** The lights stand still when the window is covered or minimised, when another app is in front, and in Low Power Mode.
- The blurred room behind the Archive and the Trash is one small still picture.

## How it was checked
Unit tests in `RoomPaintingTests` cover the painted light, that desk items are the right way up, how long painting takes, how much processor time the app uses in each mode, and that nothing moves without a visible window. Drawing by macOS itself is not in that number, so energy use needs checking in Activity Monitor on a real Mac.

## What was learned
An effect that looks small can redraw everything behind it. Ask what really changes in each frame.
