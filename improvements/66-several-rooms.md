# 66. Several rooms

**Kind:** Feature

## Goal
College, home and private things do not hang on the same wall.

## How it works
- The green button at the upper left shows the room you are in. One click opens the list: go to another room (`⌃⌥1` to `⌃⌥6`), or make a new one with a name, a look and, if you like, a lock.
- Each room has its own boards, notes, Archive and Trash, and its own look, light, wall or window, weather and desk. Kitten, music, focus timer, photos and books come along.
- Search looks in all rooms and says where a note is. The leaf shows where it goes, and can put a note into any room; you stay where you are.
- Notes, and whole boards, can be moved to another room.
- Each room has its own lock. How long rooms stay open is the same for all.

## Nothing gets lost
- Everything from before is in the first room, "My study". It can be renamed, but not deleted.
- A deleted room puts all its notes into the Trash, also those from its Archive. They are seen from every other room, and the first one that is restored brings the room back. "Undo" brings back everything at once.
- With one room, the notes file stays exactly as it was. The first change to rooms writes version 7, and the file from before it is kept beside it.
- A board of a room that is not known (from a damaged or edited file) is in the first room, never hidden.

## Locks
- Closed curtains come first: a room is locked before anything in it is loaded onto the screen.
- From a locked room only its name is shown: not its boards, not how many notes it has, and nothing in search.
- A finger or a password that was asked for in one room does not open another one.

## How it was checked
Tests follow a note through rooms, Archive, Trash, undo, backups and a new start; they cover links and snippets in each room, moving boards, damaged files, and every way in and out of a locked room.
