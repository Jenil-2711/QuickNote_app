# 58. Yarn between notes

**Kind:** Feature

## Goal
Show which notes belong together, like string on a detective's board.

## How it works
- On the lifted board, the note under the mouse shows a point on each of its four sides. Hold one and pull (a three-finger drag works too), and a string of yarn follows.
- Let go close to a point of another note, and it is tied there. Anywhere else, it is gone.
- It follows its notes when they move, and is seen on the resting board too.
- With the mouse on a string, a small button takes it off, and Undo brings it back.
- All strings are made of the same wool, red or natural: in Settings, or with a right click on the cork.

## Design choices
- The string itself never catches a click, so that words below it can still be written.
- It hangs still. Nothing swings, glows or makes a sound, except the soft pin when it is tied (if sounds are on).
- When a note goes to the Archive or the Trash, its yarn is hidden, and it returns with the note. Between two boards there is no yarn: when only one of the two notes moves, the string is taken off.
- Between two notes there is one string. Tied again, it moves to the new points.
- Only the yarn is drawn again while the mouse moves; the notes are not.

## How it was checked
Unit tests cover tying, saving, undo, notes that leave and return, other boards, damaged data, the four points on every design at every tilt, and how close is close enough.

## A mistake on the way
The first version followed the mouse with `onContinuousHover` on the board. The board view is as large as the room, and with this it caught every click beside the board: switches, remote and the way to lower the board did nothing. Now a plain view behind everything watches the mouse, and a test clicks beside the lifted board.

## What was learned
Pulling a string from one thing to another explains itself. A menu for the same thing would have needed two steps and an explanation.
