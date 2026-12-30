# 45. Arrange the desk

**Kind:** Feature

## Goal
The room should be yours: the lamp on the other side, no mug, the plant where you like it.

## How it works
- **Edit room** (the chair at the top, or the Room menu, ⌥⌘E) turns the things on the desk into separate pieces. Drag them, or put them away with ✕ and bring them back from the wooden bar at the top.
- **Reset** puts everything back, **Cancel** returns to how it was, **Done** or Esc keeps it. It is remembered between launches.
- **The light of the lamp moves with the lamp.** With the lamp put away there is no lamplight. With the remote put away, its panel opens from the Room menu.
- The notes step back while you arrange, so nothing on the board is moved by mistake.

## Design choices
- Things stand only on the desk: nothing floats and nothing covers the board. A piece dropped in a forbidden place goes to the nearest allowed one. Things nearer to you are drawn in front.
- The rule is checked again when a saved arrangement is read, so a damaged or older one can do no harm.
- While you arrange, the room is painted once without the pieces. Afterwards it is one finished picture again, so an arranged desk uses no more energy than the usual one.

## What went wrong first
The buttons Reset, Cancel and Done stood in a bar floating over the room, and clicks did not reach them, while Esc, which runs the same code as Done, worked. The exact cause in the drawing order of the window is **not proven**. The buttons now live in the wooden bar at the top, which is part of the window itself, and in the Room menu.

## How it was checked
A unit test drags random things to 4000 random places and checks every time that all stand on the desk, inside the room and clear of the board. Painting tests check that the light follows the lamp and that things put away are gone. Dragging needs checking on a Mac.

A further test goes through beginning, cancelling, resetting and finishing.

## What was learned
Controls that must always work belong in a place that is already known to work.
Splitting the room into pieces in iteration 31 was the slow part. It paid off here.
