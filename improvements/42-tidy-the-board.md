# 42. Tidy the board

**Kind:** Feature

## Goal
After a busy day notes lie everywhere. One button should put them in order, whatever notes there are, without taking your own arrangement away for good.

## How it works
- **Tidy**, at the top of the room and in the Notes menu, arranges the notes by colour, by date (newest first) or by importance.
- **Nothing covers anything:** not the papers, not the button bars, not the edge of the board.
- The notes glide to their places and keep their slight tilt.
- **Undo** puts every note back exactly where it was, at the size it had. Words typed since then are kept.
- Nothing is ever moved without pressing the button.

## The rule, for any board
1. Neat rows in the chosen order, if they fit.
2. Otherwise columns that pair a large note with small ones, as near to the order as possible.
3. If neither fits, all notes are drawn a little smaller, together, and only as much as needed. Tidying again when there is more room makes them larger, and an empty board starts at the usual size.

The room a note takes is its real paper (written down by `generate_notes.py`), its button bar and what its tilt adds. Its size is worked out in one place (`NoteMetrics`), used for drawing and for tidying.

## What went wrong first
On a real board with ten notes, four of them large, the first version pushed the rows into each other. It counted the empty margin of the artwork as paper, and it knew only plain rows. The second version solved that board, but it was made for that board. The author asked for a rule instead of a case, and that is what the third one is.

## Limits
- Notes are never drawn smaller than 40%. On a board that is too full even then, they overlap evenly and stay on the board.
- The places fit the window as it is. After making the window much smaller, tidy again.

## How it was checked
A unit test makes 600 random boards, from the smallest window to a very large screen, with 1 to 30 real notes: any design, any tilt, any length. Nothing may overlap or hang over the edge unless the notes have reached their smallest size, which happens on about 1 board in 100. The look needs checking on a Mac.

## What was learned
Solving the example is not solving the problem. Write the rule as a test, and let the machine invent the examples.
