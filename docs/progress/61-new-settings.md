# 61. Settings with everything in one place

**Kind:** Feature

## Goal
Let everybody see what can be changed in the app, and change it there. Before, Settings had no button, and most choices were spread over seven panels that one had to find first.

## How it works
- A gear in the top bar opens Settings, as `⌘,` does.
- Ten pages are always in view on the left: General, Notes and boards, Room and light, Window and seasons, Sounds and music, Focus timer, Kitten, Shortcuts, Backups and Tips.
- **Shortcuts** lists every key. **Tips** lists what can be done with the mouse, and a click on a tip shows the place in the room.
- A message about a backup or a shortcut opens the page it is about.

## Design choices
- Settings is a window of its own, so that the room can be watched while something is changed.
- The remote, the window, the music, the timer and the kitten's house keep their panels. The panel and the page use the same view, so they can never differ.
- What needs the board, such as its name and background, opens in the room.

## How it was checked
A test lays out the pages in the window. Another reads the menus as text and compares them with the list of shortcuts, so that a new shortcut cannot be forgotten.

## What was learned
A feature that has to be discovered does not exist for most people. A list of what is possible is worth as much as the possibility.
