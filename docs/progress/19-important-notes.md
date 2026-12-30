# 19. Important notes

**Kind:** Feature

## Goal
Some notes matter more than others ("pay rent" next to "ideas for later"). Pinning and priority were both on the roadmap; they were built as one clear idea instead of two half ones: **mark a note as important**.

## How it works
- A star button on each note's control bar marks or clears it.
- An important note carries a gold star badge and **stays in front of the other notes**, even when notes overlap or when you drag others around, so it is never buried.
- Search lists important notes first.
- The mark is saved with the note.

## Not breaking old files
A new field is a change to what the app saves, so the reader was made tolerant: a file written before this feature has no `isImportant` entry, and such notes simply load as not important. A unit test covers it.

## How it is checked
Unit tests cover: old notes load as not important, marking and clearing are saved, the mark survives a save and a load, important notes sort to the front, and search puts them first. By hand: star a note and watch it move in front of its neighbours and gain the badge.

## Choices and limits
- One level, not a scale of priorities. A scale (high, medium, low) can be added later if one level proves too little.
- The control bar is wider now that it has four buttons, so it can be slightly wider than a very small note.

## What was learned
Two roadmap words ("pinning" and "priority") described one need. Name the need first, then build the smallest thing that meets it.
