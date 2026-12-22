# 30. Trash, undo and daily backups

**Kind:** Feature

## Goal
Make room for bigger changes to notes by making mistakes easy to take back.

## How it works
- **Trash:** deleting a note, on the board or in the Archive, moves it to a new Trash tab. It can be restored to where it was, with its reminder, for 30 days.
- **Undo:** after a tick or a delete, a small label with an Undo button appears for eight seconds. ⌥⌘Z undoes the last one after that too. Text typed in the note since then is kept.
- **Backups:** the first time notes change each day, the file is copied as it was before that change. The newest 14 copies are kept in a `Backups` folder beside the notes file. Settings can go back to any of them.

## Design choices
- The question before deleting on the board is gone: Undo replaces it. Deleting from the Trash still asks.
- A deleted note is an ordinary note with a `deletedAt` date, so older files load as before. An earlier version of the app does not know that date: opened there, notes from the Trash show up again. Nothing is lost.
- An empty or damaged file is never backed up, and a day without changes adds no copy, so neither can push a good backup out.
- A restore first copies the notes as they are, so it can be undone from the same list.
- If a backup cannot be made, notes are still saved and the board says so.

## How it was checked
Unit tests in `TrashAndUndoTests` and `BackupTests`. The tabs, the Undo label and the backup list need checking by hand on a Mac.

## What was learned
Undo is kinder than a question: it only costs time when something went wrong.
