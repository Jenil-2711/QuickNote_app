# 25. Protecting the notes that are already there

**Kind:** Bug fix

## What happened
The whole project was read from start to finish, looking for ways to lose notes. These were found by reading the code, not by hitting them.

## Cause and fix
- **A file that could not be opened was treated like no file.** The app started empty, and its next save, even the one on quitting, could replace the old notes. Now the file is tried again before each save, and its notes come back beside the new ones. If it stays closed, it is moved aside before anything is written; if it cannot be moved, nothing is written.
- **One unknown colour condemned the whole file.** It now becomes yellow.
- **A file from a newer version lost the fields this version does not know.** It is now copied before its first change.
- **The leaf threw its draft away even when saving failed.** It now stays open and keeps the text.
- **The damaged-file message vanished on the next save.** It now stays until dismissed.
- **The trash button deleted at once.** It now asks first, as the Archive does.
- **Quitting right after ticking a note left it on the board.** It is now archived.

## How it was checked
Unit tests in `ExistingNotesTests` cover the file, colour, draft and quitting cases, and that opening and saving an ordinary file leaves it byte for byte the same. The trash question needs checking by hand.

## What was learned
"There is no file" and "the file cannot be read" are different answers.
