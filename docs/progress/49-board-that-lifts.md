# 49. A board that rests and lifts

**Kind:** Feature

## Goal
The board covered most of the room. You should see the room, and still read your notes at a glance.

## How it works
- The board **rests** at 80% of its former size (70% at first; see 50), standing on the desk. Notes can be read and boxes ticked; the buttons under the notes are hidden.
- **Click it** and it lifts to 118%, in front of everything, with the room a little darker behind it. A click on a note also puts the cursor in it.
- A click beside the board, or Esc, lowers it again. ⌥⌘B does both.
- It lifts by itself for a new note, a note opened from search or a reminder, Tidy and Select All, and rests while you arrange the desk.

## Design choices
- Notes keep their places as fractions of the cork, so nothing in the saved notes changes.
- Notes are laid out again at the new size instead of being enlarged as a picture, so words stay sharp and break in the same places.
- While it moves, only the finished picture of the board is scaled, from where it was to where it will be. The layout is done once.
- `BoardPlace` decides the size, and always keeps the whole board inside the window, whatever its shape.
- The board is now a picture of its own (`board.jpg`), lit with the same light as the room. That also prepares the wall behind it for a window.
- With Reduce Motion the board fades instead of moving. The genie effect of macOS is not open to other apps.

## How it was checked
Unit tests put the board into windows of many sizes and shapes, and check what lifts it. A painting test checks its light.

## What was learned
Lay out once, then animate the picture: it is smoother than laying everything out again for each frame.
