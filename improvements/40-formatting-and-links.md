# 40. Formatting and links

**Kind:** Feature

## Goal
Make a word stand out, write short lists, and open a web address straight from a note.

## How it works
- **⌘B** and **⌘I** make the selected words bold or italic, and take it away again. Without a selection they use the word at the cursor. Both are also in the right-click menu and the Notes menu.
- A line that starts with "- " shows a bullet. Return makes the next one, Return on an empty one ends the list.
- Web addresses are underlined. **⌘-click** opens them, so an ordinary click still places the cursor.

## Design choices
- **It is all in the text**, like the boxes of a checklist: `**bold**`, `_italic_` and `- `. The notes file keeps its format. The marks take no room and appear only while the cursor is on the words.
- **Careful rules:** a mark counts only at the edge of a word, so `snake_case`, `2*3*4` and lines of stars stay as they are.
- **Only web addresses** (http and https) can be opened, never files or programs.
- The Archive, search, reminders and VoiceOver show the words without the marks.
- The handwriting font has no italic, so the letters are slanted.

## How it was checked
`NoteMarkupTests` cover the rules, and try every place in many texts to be sure that no word is ever lost. `NoteTextBoxTests` use the real text box. A test keeps the colour of links readable on every note, day and night.

## What was learned
Trying every position by machine finds what nobody would type on purpose: here, a selection through the middle of an emoji.
