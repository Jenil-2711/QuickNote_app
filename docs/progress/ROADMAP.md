# Roadmap

Planned work, roughly in order. This is a plan, not a promise.

## Done
- [x] Open at login switch
- [x] Customizable global shortcut
- [x] Silent background mode and a one-copy guard
- [x] App icon, `.dmg` and `.zip` build script, release workflow
- [x] Release v1.0.0
- [x] Bug report and feature request templates, contribution guide, changelog
- [x] Search notes
- [x] Notes that grow with their text
- [x] Welcome tour for first-time users
- [x] Important notes (a star that keeps a note in front)
- [x] Accessibility and keyboard navigation (first pass, then moving notes by keyboard and a contrast check)
- [x] Reminders and notifications
- [x] Build script tidy-ups: it checks its own output, no leftover app copy, optional Apple-Silicon-only build
- [x] More automated tests (data safety), GitHub Actions build and test, release routine
- [x] Trash, undo and daily backups
- [x] Day and night, lamp, switches and light remote
- [x] Checklist notes
- [x] Bold, italic, bullet points and links
- [x] Note templates
- [x] Tidy the board
- [x] Select many notes, soft sounds
- [x] Arrange the desk
- [x] Photo frames and named books
- [x] Ambient sounds and your own music
- [x] A board that rests and lifts
- [x] A window with a view, weather you choose, sunset and a candle
- [x] Other walls
- [x] Focus timer
- [x] A kitten with a house and a bell
- [x] Seasons
- [x] Several boards
- [x] Pictures on notes
- [x] Yarn between notes
- [x] Board backgrounds
- [x] A cushion and a window ledge for the kitten
- [x] Settings with everything in one place
- [x] Pin what you copied: snippets and links
- [x] A lock with Touch ID, curtains and a flip board
- [x] Encrypted notes with a recovery key
- [x] A second look for the room: the Night studio
- [x] Several rooms with their own boards and notes
- [x] A third look: the High-rise, with a view for every room
- [x] A fourth look: the Old library
- [x] A fifth look: the Night train
- [x] A sixth look: the Attic
- [x] A seventh look: the Café corner, with a view for every room
- [x] A login, and the same notes on every Mac

## Next
- [ ] Drop Intel (x86_64) support when the SDK removes it (`build_app.sh --arm64-only` is ready), and move to `diskutil` once older macOS versions are dropped

## Later
- [ ] Siri: add a note, start the focus timer, read my notes. Built and tried on macOS 27.3; macOS read the actions, but the new Siri did not use them. To try again after a macOS update.
