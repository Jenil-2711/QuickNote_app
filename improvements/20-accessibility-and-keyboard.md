# 20. Accessibility and keyboard navigation

**Kind:** Polish

## Goal
The app should be usable with VoiceOver and without a mouse. Until now buttons were icons with no names, and many actions were mouse-only.

## What was added
- **VoiceOver labels** on every control that was only an icon: tick, colour, important star, delete, the colour dots on the leaf, the tabs, New Note, Restore, Delete and Empty Archive in the Archive, the search field and the shortcut recorders.
- **Notes read out sensibly**: a note is announced as what it says, then what is special about it ("Pay rent, important, Peach colour"), using one small function that is unit-tested (`Note.accessibilitySummary`). The same text is used in the Archive and in search results, where a result also announces "Opens the note" and can be activated from VoiceOver.
- **Decoration is hidden from VoiceOver**: the room picture, the fairy lights, push-pins, the star badge and the note artwork.
- **A Notes menu with keyboard shortcuts**: New Note (⌘N), Show Board (⌘1), Show Archive (⌘2), Search Notes (⌘F), Quick Capture (⇧⌘N) and Welcome Tour.
- **Reduce Motion**: with that option on in System Settings, the fairy lights stay still.

## How it is checked
Unit tests cover the text that VoiceOver reads for a note (plain, empty, important and archived, long and multi-line). The rest is checked by hand with VoiceOver switched on (⌘F5) and by using the Notes menu and the Tab key without touching the mouse.

## Limits
- Notes cannot be moved around the board with the keyboard yet; arrow-key nudging could be added.
- The twinkling lights are the only animation that follows Reduce Motion; the short fade when ticking a note does not yet.
- Colours were not audited for contrast.

## What was learned
An icon is only a picture until it has a name. Writing the names also showed which actions had no keyboard route at all.
