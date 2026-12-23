# 50. Easier to read, and standing on the desk

**Kind:** Polish

## Problem
On the resting board the words were 70% of their usual size, like the paper. On a board that Tidy had filled with smaller notes the two added up, and the words were about half their usual size. The board also ended a little above the desk, so it seemed to float.

## Solution
- The board rests at **80%** and stands on the desk, with a small shadow where it touches. The pencils and other things on the desk stay in front of it.
- The words no longer shrink with the paper. Each note shows them as large as its paper has room for, up to the size chosen in Settings. Only a note that is full of text has smaller words.
- **Notes grow into the free cork around them**, up to their usual size, and move a little to make room for each other. Notes you laid over each other stay that way. This is only how they are shown; their saved places and sizes do not change, and when the board lifts they glide back to them.
- No word is broken in two to make it larger.

## How it was checked
300 random boards check that no note leaves the cork or newly covers another. Unit tests cover short, full and empty notes in every design. The author judged how it reads.

## What was learned
A size that looks right in a preview still has to be read for a day. Text and paper do not have to shrink together.
