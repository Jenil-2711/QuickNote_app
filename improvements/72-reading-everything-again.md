# 72. Reading everything again

**Kind:** Bug fixes

After seven looks and several rooms, the whole project was read again, line by line. This is what was found and changed.

## Your notes
- **A finished note could become invisible.** Delete a room, then restore a *finished* note of it from the Trash: the room stayed deleted, so the note was in no Archive and no Trash. It was still in the file. Now it brings its room back, as every other note did, and a file with such a note is healed when it is opened.
- **Going back to a backup** removed notes again at once if their 30 days in the Trash were over. They now get their days again.
- **Undo after deleting an empty room** could bring it back without its boards.
- **Changing the encryption key** now stops before it touches anything when the Keychain does not answer.

## The lock
- A deleted room with a lock came back without it. It now has its lock again.
- When the time was over while you were in a room without a lock, the search window still showed notes of the locked ones. It closes now.
- "Lock Now" works from every room.
- When encryption is switched on, reminders that macOS had already shown are removed: they still had the words of the notes.

## The rooms
- Up to **eight** rooms, so that each look can have one. The list has smaller rows, and "New room" shows the looks in two rows: with seven of them it had become too tall for the window.
- A view that came with a look goes with it. Before, the Skyline of the High-rise stayed behind in the study.
- In the attic, the train, the library and the café, only a click on the glass opens the panel for the window, not one on the wall.
- The switches by the kitten's house are dark on dark walls. The kitten and the focus timer are in the light of their own room.

## Smaller things
- Two shortcuts could listen for new keys at the same time.
- A very long number in a reminder made the app quit.
- Backspace and Esc no longer reach the board behind an open panel, and panels do not wait behind a closed window.

## The pictures
All pictures in the README are new: whole windows of the app with example notes, put together from its own drawings.

## What was learned
Adding one more of something, such as a look or a room, needs a look at every place that shows all of them. The tests now check that these panels fit the smallest window.
