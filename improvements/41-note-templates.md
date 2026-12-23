# 41. Note templates

**Kind:** Feature

## Goal
Many notes start the same way: a shopping list, a plan for the day, an assignment. They should be ready to fill in.

## How it works
- A small **arrow beside New Note** opens sixteen templates in four groups: Everyday, Study, Work and Ideas. They are in the Notes menu too. New Note itself still makes a blank note.
- The new note gets its own colour and design, and the cursor stands where the first words are missing.
- **Save as Template** in the right-click menu of a note adds it to "My templates": the same words, colour and design, with every box unticked, named after its first line. Right-click a template to remove it.

## Design choices
- The list was shown as pictures and approved before anything was built. The pictures showed two mistakes early: designs with printed boxes show every tick box twice, and a line can hold only one box.
- A template is only a start. Changing or removing it never changes a note.
- Your templates are in their own file, `templates.json`, so they can never touch the notes file. A damaged file is kept aside.

## Limits
- Your templates are not part of the daily backups yet.
- A template cannot be renamed; save it again from a note with another first line.

## How it was checked
Unit tests cover the sixteen templates, where the cursor goes, saving, names, removing and a damaged file. The panel needs checking on a Mac.

## What was learned
A picture of the plan is the cheapest test there is.
