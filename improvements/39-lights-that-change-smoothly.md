# 39. Lights that change smoothly

**Kind:** Polish

## What happened
Choosing another colour for the lights made them start over, and the room jumped to the new colour.

## Cause
Every change stopped the movement, swapped the picture at once and began the movement again from its first step. The same happened every few minutes at dawn and dusk.

## Fix
- A new colour, the lamp or the time of day fades in within about half a second while the lights keep moving. The notes fade together with the room.
- A new speed or brightness needs a new movement, but it carries on from the point the old one had reached.

## How it was checked
A unit test changes the colour while the lights chase and checks that the movement was not restarted, then changes the speed and checks that it carries on. The look needs checking on a Mac.

## What was learned
Change only what changed. Starting everything again is easier to write, but people see it.
