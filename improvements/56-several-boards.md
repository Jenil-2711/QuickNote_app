# 56. Several boards

**Kind:** Feature

## Goal
Keep things apart that do not belong together, such as home, college and ideas.

## How it works
- Paper tabs stand behind the upper edge of the board. A click changes boards, `+` adds one, and a right click renames, colours, moves or deletes it. There can be eight.
- With one board there are no tabs, and the room looks as it did before. The first extra board is made with a right click on the cork or in **Notes > Boards**.
- **Move to Board** is in the menu of a note and in the bar for selected notes.
- The leaf shows the board a note goes to: the one used last, unless you choose another.
- Search looks through all boards and opens the right one. The Archive and the Trash are shared, and say which board a note came from.
- Each board remembers how large its notes are drawn after tidying.

## Keeping notes safe
- A note without a board belongs to the first one, "Home". So everything written before is there, in its place.
- While there is only "Home", the notes file stays exactly in the format it had. The first extra board changes the format; the file from before that is copied beside it first.
- Notes and boards are saved in one file and in one step, so one can never be newer than the other.
- A note whose board is unknown gets a board of its own, instead of being hidden or mixed with others.
- Deleting a board asks first. Its notes go to the Trash, and the first note that comes back brings the board with it. The last board cannot be deleted.

## How it was checked
Unit tests cover old files, the copy before the change, damaged board names, moving, deleting, undoing, backups, and tabs that fit above the board in windows of every shape.

## What was learned
The safest change of a file format is one that does not happen until it is needed.
