# Improvements log

This project was not built in one go. It grows in small steps: a feature is added, tested on a real Mac, something breaks or feels wrong, the cause is tracked down, and the fix is written up here. Each entry follows the same shape: **what happened, the cause, the fix, how it was checked, and what was learned.**

Newest entry last. Plans for what comes next are in [ROADMAP.md](ROADMAP.md), and the lessons that keep repeating are collected in [LESSONS.md](LESSONS.md).

## How this project is built

- It is built by its author with AI pair-programming help (Claude). The author runs and tests every change on a real Mac and reports what is wrong; the cause is then diagnosed and fixed. Most bugs in this log were found that way, by hands-on testing rather than by guessing.
- Logic is covered by unit tests (`swift test`: storage, damaged-file recovery, failing disk, archive, shortcut rules). Behaviour that only a person can judge (clicking, dragging, the Dock, login) is checked with the manual checklists written in each entry.
- Where a cause was **not** fully proven, the entry says so instead of pretending.

## Timeline

| # | Iteration | Kind |
|---|---|---|
| 01 | [Notes engine and safe storage](01-notes-engine-and-safe-storage.md) | Foundation |
| 02 | [Leaf quick-capture and global shortcut](02-leaf-quick-capture.md) | Feature |
| 03 | [Drag, tick, delete and Esc did not work](03-board-interaction-bugs.md) | Bug fix |
| 04 | [The virtual study room](04-virtual-study-room.md) | Feature |
| 05 | [Notes could only be ticked in the order they were added](05-note-order-click-blocking.md) | Bug fix |
| 06 | [Empty Archive, and a button that did nothing](06-empty-archive.md) | Feature + bug fix |
| 07 | [Eight stationery note designs](07-eight-note-designs.md) | Feature |
| 08 | [A shortcut you can change in Settings](08-custom-shortcut.md) | Feature |
| 09 | [A real app: icon, installer, release workflow](09-real-app-and-installer.md) | Packaging |
| 10 | [Silent background mode and Open at login](10-silent-background-mode.md) | Reliability |
| 11 | [One copy at a time](11-single-instance-guard.md) | Reliability |
| 12 | [A translucent, backlit leaf](12-translucent-leaf.md) | Feature |
| 13 | [A new app icon](13-app-icon.md) | Polish |
| 14 | [Release v1.0.0](14-release-v1.md) | Packaging |
| 15 | [Search notes](15-search-notes.md) | Feature |
| 16 | [Notes that grow with their text](16-notes-grow-with-text.md) | Feature |
| 17 | [Tests, automatic checks and a release routine](17-tests-ci-and-release-routine.md) | Engineering quality |
| 18 | [A welcome tour for first-time users](18-onboarding.md) | Polish |
| 19 | [Important notes](19-important-notes.md) | Feature |
| 20 | [Accessibility and keyboard navigation](20-accessibility-and-keyboard.md) | Polish |
| 21 | [Build script tidy-ups](21-build-script-tidy-ups.md) | Packaging |
| 22 | [Reminders](22-reminders.md) | Feature |
| 23 | [Reminders set like an alarm](23-alarm-style-reminders.md) | Feature |
| 24 | [The room window follows you across desktops](24-room-stays-on-its-desktop.md) | Bug fix |
| 25 | [Protecting the notes that are already there](25-protect-existing-notes.md) | Bug fix |
| 26 | [Things that quietly did not work](26-things-that-quietly-failed.md) | Bug fix |
| 27 | [Clearer search, stronger contrast, less motion](27-clearer-search-and-contrast.md) | Polish |
| 28 | [Automatic tests that run again, and smaller screenshots](28-ci-runs-again-and-smaller-screenshots.md) | Engineering quality |
| 29 | [Moving notes with the keyboard](29-move-notes-with-the-keyboard.md) | Feature |
| 30 | [Trash, undo and daily backups](30-trash-undo-and-backups.md) | Feature |
| 31 | [A room with working lights](31-living-room-lights.md) | Feature |
| 32 | [Lights that save energy](32-lights-that-save-energy.md) | Performance fix |
| 33 | [Notes darken with the room](33-notes-darken-with-the-room.md) | Polish |
| 34 | [A white strip on every note](34-white-strip-on-notes.md) | Bug fix |
| 35 | [Blink and chase](35-blink-and-chase.md) | Feature |
| 36 | [A tidier desk](36-tidier-desk.md) | Polish |
| 37 | [Checklist notes](37-checklist-notes.md) | Feature |
| 38 | [A chase you can see](38-a-chase-you-can-see.md) | Polish |
| 39 | [Lights that change smoothly](39-lights-that-change-smoothly.md) | Polish |
| 40 | [Formatting and links](40-formatting-and-links.md) | Feature |
| 41 | [Note templates](41-note-templates.md) | Feature |
| 42 | [Tidy the board](42-tidy-the-board.md) | Feature |
| 43 | [Select many notes](43-select-many-notes.md) | Feature |
| 44 | [Soft sounds](44-soft-sounds.md) | Feature |
| 45 | [Arrange the desk](45-arrange-the-desk.md) | Feature |
| 46 | [Photo frames](46-photo-frames.md) | Feature |
| 47 | [Named books](47-named-books.md) | Feature |
| 48 | [Sound in the room](48-sound-in-the-room.md) | Feature |
| 49 | [A board that rests and lifts](49-board-that-lifts.md) | Feature |
| 50 | [Easier to read, and standing on the desk](50-readable-resting-board.md) | Polish |
| 51 | [A window with a view](51-window-with-a-view.md) | Feature |
| 52 | [Other walls](52-other-walls.md) | Feature |
| 53 | [Focus timer](53-focus-timer.md) | Feature |
| 54 | [A kitten](54-a-kitten.md) | Feature |
| 55 | [Seasons](55-seasons.md) | Feature |
| 56 | [Several boards](56-several-boards.md) | Feature |
| 57 | [Pictures on notes](57-pictures-on-notes.md) | Feature |
| 58 | [Yarn between notes](58-yarn-between-notes.md) | Feature |
| 59 | [Board backgrounds](59-board-backgrounds.md) | Feature |
| 60 | [A cushion and a window ledge for the kitten](60-cushion-and-ledge.md) | Feature |
| 61 | [Settings with everything in one place](61-new-settings.md) | Feature |
| 62 | [Snippets and links](62-snippets-and-links.md) | Feature |
| 63 | [Lock with Touch ID](63-lock-with-touch-id.md) | Feature |
| 64 | [Encrypted notes](64-encrypted-notes.md) | Feature |
| 65 | [A second room](65-night-studio.md) | Feature |
| 66 | [Several rooms](66-several-rooms.md) | Feature |
| 67 | [The High-rise](67-high-rise.md) | Feature |
| 68 | [The Old library](68-old-library.md) | Feature |
| 69 | [The Night train](69-night-train.md) | Feature |
| 70 | [The Attic](70-attic.md) | Feature |
| 71 | [The Café corner](71-cafe-corner.md) | Feature |
| 72 | [Reading everything again](72-reading-everything-again.md) | Bug fixes |
| 73 | [A README you can see](73-a-readme-you-can-see.md) | Documentation |
| 74 | [A login, and the same notes on every Mac](74-the-same-notes-on-every-mac.md) | Feature |
