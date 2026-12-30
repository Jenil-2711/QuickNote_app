# 57. Pictures on notes

**Kind:** Feature

## Goal
A photo or a screenshot often says more than words. A note can carry one.

## How it works
- Drop a picture on a note, press `⌘V` while writing in it, or right-click the note and choose **Add Picture…**. On the empty cork, a dropped picture becomes a new note.
- It is taped above the words like a small print, whole and never cropped. The note grows to make room.
- A click shows it large; a click or Esc puts it away. A right click replaces it, saves a copy or removes it, and Undo brings it back.
- The leaf takes a picture by dropping or with `⌘V`.
- Copied words are still pasted as words, also when an app such as a spreadsheet copies a picture along with them.

## Design choices
- **Originals are never changed.** The app makes its own copy, up to 2400 pixels long so that a screenshot can be read, without the place and date of the photo.
- **One picture for each note**, so that notes stay calm.
- **A copy is deleted only when nothing needs it**: no note, no note in the Trash, no backup and no older notes file beside them. If any of these files cannot be read, nothing is deleted. Backups therefore stay small and still bring their pictures back.
- The notes file changes its format only when the first picture is added, after a copy of the file has been made. It never changes back, so there is one such copy and not many.
- Dropping uses the usual way of macOS on the board, and the text box of a note passes pictures on to its note.

## How it was checked
Unit tests cover the layout on every design with narrow and wide pictures, saving, undo, damaged data, what is pasted as words or as a picture, and which copies are deleted.

## What was learned
Deleting files is safest when the question is not "is this used here?" but "is its name found anywhere?".
