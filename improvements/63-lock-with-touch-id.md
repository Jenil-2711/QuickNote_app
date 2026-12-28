# 63. Lock with Touch ID

**Kind:** Feature

## Goal
Nobody who sits down at your Mac or looks over your shoulder can read your notes in the app.

## How it works
- Switch it on in **Settings > Notes and boards > Lock**. Switching it on or off needs you.
- Linen curtains cover the board. In front of them hangs a flip board as in old railway stations: LOCKED, and below it TOUCH ID TO OPEN, NOT MATCHED or USE PASSWORD.
- With the right finger it turns to OPEN, WELCOME. It goes up, and the curtains slide apart from the middle while their folds close up.
- It locks when the app starts, and immediately (when the room closes) or after 1, 5 or 10 minutes without using the app. If you like, also when the Mac sleeps or its screen locks. **Notes > Lock Now** is `⌃⌘L`.
- The room stays alive: window, light, sound, focus timer and kitten.

## What is hidden
The board, Archive, Trash, search, the names of boards, your own templates, the list of backups, and the words in reminders. New notes can still be written on the leaf or pinned with the shortcut; they are hidden at once.

## What it does not do
The file with the notes is not encrypted by this. Someone who uses your Mac account can still open the file, unless [encryption](64-encrypted-notes.md) is on.

## Design choices
- Behind closed curtains the board does not exist: it is not drawn, and a screen reader cannot find it either.
- Apple's own Touch ID sign is part of the room, so no window of macOS is needed for a finger. The app gets only yes or no.
- The app waits for a finger only while the curtains can be seen and the app is in front. A late answer to an earlier question counts for nothing.
- The password of the Mac always works. If that password was removed, the curtains open: never locked out of your own notes.
- The folds are two pictures that are squeezed and faded into each other, which costs little. The flip board draws only while its letters turn. There is no sound, and with "Reduce Motion" nothing slides or flips.

## How it was checked
Unit tests with a stand-in for macOS cover every answer, the times, sleep, late answers, switching on and off, and what was asked for while locked. Others cover the letters, the reminders and the pictures.
