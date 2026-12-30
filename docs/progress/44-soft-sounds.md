# 44. Soft sounds

**Kind:** Feature

## Goal
The room should feel a little more real for those who like it, and stay silent for everyone else.

## How it works
- Three short sounds: a **pin** in cork when a note is pinned, a **pencil tick** when a note or a tick box is finished, and a **rustle of paper** when notes go to the Trash.
- They are **off until you switch them on** in Settings, where a slider sets their volume.

## Design choices
- Like the artwork, the sounds are made by a script (`scripts/generate_sounds.py`), so there is nothing to license and they can be changed.
- They last at most 0.62 seconds and stay below half of full volume. A group of notes makes one sound, not many.

## How it was checked
Unit tests cover that sounds are off at first, that the choice is remembered, that every file is there and short, and which action plays which sound. How they sound can only be judged by listening.

## What was learned
"Quiet by default" is not only about volume: the best default for a sound is no sound.
