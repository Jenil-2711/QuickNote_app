# 26. Things that quietly did not work

**Kind:** Bug fix

## What happened
The same review found features that could fail without telling anyone.

## Cause and fix
- **Settings… in the menu bar** relied on an undocumented action that is not supported from macOS 14 on. The app now opens its own window.
- **A shortcut taken by another app** was only mentioned in Settings. The menu bar icon and the board now say so.
- **A reminder with notifications switched off** looked normal. Its bell is now crossed out, and it is scheduled when notifications come back.
- **A reminder more than 30 days ahead** was refused with "Pick a time in the future". It now gives the real reason.

## How it was checked
A unit test covers the reminder message. The Settings window, the shortcut warning and the bell need checking by hand on a Mac.

## What was learned
A feature that fails should say so where the user is already looking.
