# 43. Select many notes

**Kind:** Feature

## Goal
Clearing up after a finished project should not mean clicking twenty small buttons.

## How it works
- **⇧-click** notes to select them, or **draw a box** on the empty board. With ⇧ held, the box adds to the selection. ⇧⌘A selects every note on the board.
- Selected notes have a green outline, and a bar appears at the top: six colours, Important, Archive and Trash.
- **Drag one of them** and all move together. They stop together at the edge, so their arrangement stays the same.
- **Backspace** moves them to the Trash. **Esc** or a click on the empty board clears the selection.
- **Undo** takes back the whole group in one step.

## Design choices
- Undo gives back only what the step changed (the place, the look, or whether a note is finished or deleted), so words typed since then are always kept.
- While you write in a note, ⇧-click selects text there, as in every other app.
- Important marks all selected notes, and clears the mark only when all of them have it.

## How it was checked
Unit tests in `SelectionTests` cover every action, Undo, the edge of the board, and that notes in the Archive or the Trash are never touched. Clicking, the box and dragging need checking on a Mac.

## What was learned
One step for the user must be one step for Undo, one save and one sound.
