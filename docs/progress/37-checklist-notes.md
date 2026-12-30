# 37. Checklist notes

**Kind:** Feature

## Goal
A shopping list or the steps of a task should be ticked off one by one, inside one note.

## How it works
- A **list button** on every note turns its lines into tick boxes, and back into plain text. With text selected it changes only those lines, so one note can hold ordinary lines and boxes.
- Click a box to tick it. The line is struck through but stays readable.
- **Return** starts the next box, Return on an empty box ends the list, and Backspace right after a box removes it.
- **⌘K** ticks the line with the cursor and **⇧⌘K** gives it a box. Both are in the Notes menu.
- A note with every box ticked stays on the board until you tick the note itself.

## Design choices
- **The boxes are part of the text.** A line starts with "☐ " or "☑ ". So the notes file keeps its format, old notes are untouched, and an older version of the app still shows the list, with symbols instead of drawn boxes.
- **The rules are one small tested piece** (`Checklist`), separate from the text box that uses them.
- The writing area is now the app's own text box (`NoteTextBox`), because SwiftUI's cannot tell which box was clicked. It never shows a scroll bar, and each note has its own undo.
- Going back to plain text forgets which boxes were ticked; ⌘Z brings them back.

## Limits
- The leaf has no list button yet: pin the note, then press the button on the board.

## How it was checked
Unit tests in `ChecklistTests` cover every rule, with emoji, empty lines and any cursor position. `NoteTextBoxTests` use the real text box: the button, undo, a click on a box, Return and Backspace. The look needs checking on a Mac.

## What was learned
Store what a person would type, and draw it nicely: then nothing can be lost in between.
