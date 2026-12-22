# 25. A review of the whole app

**Kind:** Bug fix

## What happened
The whole project was read from start to finish, looking for ways to lose notes and for things that quietly do not work. These problems were found by reading the code, not by hitting them.

## Notes that could be lost
- **A file that could not be opened was treated like no file.** The app started empty, and its next save, even the one on quitting, replaced the old notes. Now the file is tried again before each save and its notes come back beside the new ones. If it stays closed, it is moved aside before anything is written, and if it cannot be moved, nothing is written.
- **One unknown colour condemned the whole file.** It now becomes yellow. A file from a newer version is copied before its first change.
- **The leaf threw its draft away even when saving failed.** It now stays open and keeps the text.
- **The damaged-file message vanished on the next save.** It has its own notice now, until dismissed.
- **The trash button** asks first, and **ticking then quitting** still files the note.

## Things that quietly did not work
- **Settings… in the menu bar** used an undocumented action that stopped working in macOS 14. The app opens its own window.
- **A shortcut taken by another app** was only mentioned in Settings. The menu bar icon and the board now say so.
- **A reminder with notifications off** looked normal. Its bell is now crossed out, and it is scheduled when notifications come back.
- **The automatic tests were not running**: GitHub had retired the Mac version the workflow asked for, so every run was cancelled. It now uses `macos-15`.

## Smaller changes
Search counts what it does not show, long results scroll, and archived notes are scrolled to. Notes can be moved with the keyboard. The tick and the welcome tour follow Reduce Motion. Faded text, buttons and icons were measured and darkened to at least 4.5 to 1 on paper. Screenshots were compressed.

## How it was checked
Unit tests in `ExistingNotesTests` cover each way of losing notes, and that opening and saving an ordinary file leaves it byte for byte the same. Windows, menus, notifications, focus and VoiceOver need checking by hand on a Mac.

## What was learned
"There is no file" and "the file cannot be read" are different answers. And a check that never runs looks a lot like a check that passes.
