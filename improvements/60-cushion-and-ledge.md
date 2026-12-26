# 60. A cushion and a window ledge for the kitten

**Kind:** Feature

## Goal
Give the kitten places of its own, so that it has more to do than to sit on the desk or be at home.

## How it works
- A **cushion** lies on the desk. Click it, and the kitten walks there, lies down flat, and falls asleep after a while. Click the kitten, and it rolls over and plays with a ball of yarn for a few seconds.
- A **ledge** hangs at the window, opposite the house. Click it, and the kitten sleeps there with its back to you and its tail hanging down. The tail moves a little now and then.
- Click its **house**, and it goes home from wherever it is. When it is at home already, the click opens the panel to change it, as before; a right click always offers both.
- When you tick a note, the kitten is happy for a moment, without a sound.
- The cushion can be moved or put away with **Edit room**, and has five colours in the panel of the kitten. The ball has the colour of the yarn between the notes.
- The bell still calls it to the middle of the desk, and press and hold still sends it home, like a click on the house.

## Design choices
- It plays only when you click it, never by itself.
- The ledge is in the narrow piece of window beside the resting board, where it hides little of the view and nothing hides the kitten.
- There is one rule for all ways: down to the desk, across it, and up again. So a new place needs only its own steps, and the cushion may lie anywhere.
- Cushion and ledge come with the kitten. Without one, the room looks as before.
- Longer poses are drawn a little smaller on the sheet and shown larger, so that every pose still has the same cell.

## How it was checked
Unit tests go every way between all places, with the cushion at five spots: no gaps, no sudden jumps, never outside the room. Other tests cover kittens saved before this change, the cushion being put away while the kitten lies on it, and how both are painted.

## What was learned
A way described by its two ends needs one function. Ways written down one by one would have been twelve.
