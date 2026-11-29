# 18. A welcome tour for first-time users

**Kind:** Polish

## What was missing
A new user opened the app and saw a cork board with nothing on it. Nothing said that the shortcut was the main way in, that the window can be closed without turning the app off, or that notes can be searched.

## What was added
A short tour, shown the first time the room opens, on a paper card over the dimmed room. Four pages:
1. Welcome.
2. **Catch a thought**: the quick-capture shortcut, shown as a keyboard key (it follows the shortcut the user has chosen).
3. **Find it again**: tick a note to archive it, and the search shortcut.
4. **It stays out of your way**: closing the window or pressing ⌘Q keeps the shortcuts alive, Quit Completely lives in the menu bar, and an Open at login switch.

Skip (Esc) is always available, and the tour can be replayed from the menu bar (Welcome Tour) or from Settings (Help).

## A design decision
The first version asked "Open at login?" in a separate system dialog the first time the app ran. That would have appeared on top of the tour, so the question moved into the last page and the old dialog was removed. People who skip the tour can still use the switch in Settings.

## How it is checked
A unit test covers remembering that the tour has been seen. The tour itself is checked by hand: first launch shows it, finishing or skipping it hides it for good, and the replay buttons bring it back.

## What was learned
Onboarding is also a place to remove other first-run interruptions, so the first minute has one clear story instead of two competing prompts.
