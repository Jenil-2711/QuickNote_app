# Changelog

All notable changes are listed here. The longer story of each change, including bugs and what was learned, is in [`docs/progress/`](docs/progress/).

## [Unreleased]

### Changed
- The app no longer contains the names of the folders it was built in.

## [1.0.0] - 2026-12-30

First public release.

### Added
- Global shortcut (default ⌃⌥N, changeable in Settings) that opens a translucent leaf to write on
- Cork board of sticky notes in eight stationery designs and six pastel colours
- Tick a note to move it to the Archive; restore it, delete it, or empty the Archive
- A virtual study room with fairy lights, drawn entirely by the scripts in `scripts/`
- Runs quietly in the menu bar; the Dock icon appears only while the room window is open
- Optional Open at login
- One-copy guard, so a second launch hands over to the first
- Safe storage: atomic saves, damaged files set aside, autosave
- `.dmg` and `.zip` builds for Apple Silicon and Intel, built by `scripts/build_app.sh`
- **Search notes**: a second global shortcut (default ⌃⌥F, changeable in Settings) opens a search window. Type to filter your notes, use the arrow keys, press Return to jump to the note.
- **Welcome tour** for first-time users (replay it from the menu bar or Settings).
- **Important notes**: a star on each note keeps it in front of the others and first in search.
- **Accessibility**: VoiceOver labels on every control, notes read out sensibly, a Notes menu with keyboard shortcuts (⌘N, ⌘1, ⌘2, ⌘F, ⇧⌘N), and the fairy lights respect Reduce Motion.
- **Reminders**: a bell on each note opens a picker; at the chosen time macOS shows a notification, and clicking it opens the note.
- **Keyboard**: ⌘] and ⌘[ move between notes, ⌥⌘ with an arrow key moves the note you are writing in (VoiceOver has the same moves as actions).
- **Trash**: deleted notes can be restored for 30 days, and the last tick or delete can be undone (⌥⌘Z).
- **Backups**: one copy a day of your notes, the last 14 kept on your Mac; go back to one from Settings.
- **The same notes on every Mac**, only if you want it: sign up with Google and a code from your email. The notes are kept in a hidden folder of your own Google Drive, encrypted if you use encryption. Without an account everything works as before.
- **Rooms**: up to eight, each with its own boards, notes, Archive, Trash, light, wall, desk and, if you like, its own lock. The green button at the upper left takes you there. Search looks in all of them.
- **A seventh look, the Café corner**: brick, an awning and three hanging lamps. Its view, the Street, is there for every room.
- **A sixth look, the Attic**: sloping beams, a string of lights and a round window with shutters.
- **A fifth look, the Night train**: polished wood, red curtains and a window you can close with a blind.
- **A fourth look, the Old library**: books up to the ceiling, mahogany and brass lights in any colour.
- **A third look, the High-rise**: steel, pale stone and a window from floor to ceiling. Its view, the Skyline, is there for every room.
- **A second look, the Night studio**: dark slats, black oak and light strips in the colour of the light remote.
- **Stars** as a wall, in every room.
- **Encrypt your notes**, their backups and pictures. The key stays in the Keychain of your Mac; a random recovery key, only for you, opens them on a new one. Off until you switch it on.
- **Lock your notes** with Touch ID or the password of your Mac: linen curtains and a flip board, off until you switch it on.
- **Pin what you copied** in any app, words or a link, with keys you choose (off until you switch it on). A small sheet asks first. Links and snippets have boards of their own, with long strips, that exist only while something is on them.
- **New Settings** behind a gear in the top bar: ten pages with everything that can be changed, all shortcuts, and tips for the mouse.
- **A cushion and a window ledge for the kitten**: click one, and the kitten walks there. On the cushion it lies flat, sleeps, and plays with a ball of yarn when you click it. On the ledge it sleeps facing the window. A click on its house sends it home. It is happy for a moment when you finish a note.
- **Board backgrounds**: cork, dark cork, green felt, chalkboard, linen or a white pinboard, for each board.
- After a goodbye, the kitten can come back as it was, and a message says where.
- **Yarn between notes**: move the mouse over a note, and pull a string from one of its four points to a point of another note. It follows its notes and is made of red or natural wool.
- **Pictures on notes**: drop a picture on a note, paste it or choose it, and it is taped above your words. A click shows it large. The leaf takes pictures too, and a picture dropped on the cork becomes a new note. The app keeps its own copies and never changes the originals.
- **Several boards**: up to eight, each with its own notes, name and colour. Paper tabs behind the board change between them, the leaf shows where a note goes, and notes can move to another board. Your notes stay on the first board, "Home".
- **Seasons**: the leaves and small plants in the room change through the year, with a monsoon in India and the other way round in the south. Follow the calendar, stay in one season, or switch them off.
- **A kitten**, if you want one: eight colours, a bow and a name. Ring the bell under its house and it comes; click to pet it, press and hold to send it home.
- **Focus timer**: a small clock on the desk for rounds of work and breaks, with two soft notes at the end. Nothing starts by itself.
- **Other walls**: dark wood, brick, hexagons with light behind them in the colour of your string of lights, or a picture of your own.
- **A window behind the board**: sea, mountains, hills, a city, or a picture of your own, by day, at sunset and at night. You choose the weather: clear, cloudy, rain, storm, snow, fog or autumn wind.
- **Always sunset**, and a **candle** in the lantern on the shelf.
- **A board that rests and lifts**: it stands a little smaller on the desk, so that you see more of the room. Click it and it comes forward, larger than before; click beside it or press Esc and it goes back.
- **Sound in the room**: rain, rain on a window, fireplace, forest, sea and night, or your own music from your Mac. Silent until you switch it on; it plays on while you use other apps and stops when you close the room.
- **Photo frames**: put your own pictures in the two frames on the shelves, filling the frame or with a border, never stretched.
- **Named books**: give the seven books on the shelf titles, from a list of 1,000 or your own, and mark them as want to read, reading or finished.
- **Edit room**: drag the things on the desk, put them away and bring them back. The light of the lamp moves with it. Your arrangement is remembered.
- **Select many notes**: ⇧-click notes or draw a box around them, then move, colour, star, archive or delete them together. Undo works for the whole group.
- **Soft sounds** for pinning, finishing and deleting a note. Off until you switch them on in Settings.
- **Tidy**: a button puts the notes on the board in order, by colour, date or importance, so that none covers another. On a full board all notes become a little smaller. Undo puts everything back.
- **Templates**: sixteen ready-made notes behind the arrow beside New Note, and "Save as Template" to add your own.
- **Formatting and links**: ⌘B and ⌘I make words bold or italic, a line starting with "- " becomes a bullet point, and ⌘-click opens a web address.
- **Checklists**: a button on each note turns its lines, or only the selected ones, into tick boxes and back. Click a box to tick it; Return starts the next one. ⌘K ticks the line you are on, ⇧⌘K gives it a box.
- **Day and night**: the light in the room follows the time, stays at day or night, or matches macOS.
- **Lights**: a lamp you can click and dim, switches on the wall, and a remote for the string of lights: colours, six modes (twinkle, steady, slow blink, blink, chase and colour flow), speed and brightness.

### Changed
What is different from the first builds, which were never released:

- Deleting a note moves it to the Trash, with an Undo button.
- Notes, switches and panels darken with the room at night, and stay easy to read. The leaf, search and Settings darken when macOS is in Dark Mode.
- The desk is tidier: nothing stands in front of the board any more, the notebook lies straight with its pen beside it, and things that belong together stand together.
- Buttons, small text and icons have more contrast, and windows keep their light paper look in Dark Mode.
- The fade when ticking a note and the welcome tour respect Reduce Motion.
- The screenshots in the repository are much smaller.
- Search scrolls when long results do not fit.
- Search says how many notes match when it shows only some of them, and opening an archived note scrolls to it.
- Reminders are set like an alarm: a countdown in any hours, minutes and seconds (with +1 min, +5 min, +10 min, +30 min and +1 hr buttons), or an exact date and time. The four fixed choices are gone.
- Settings now shows both shortcuts in one place.
- The first-run "Open at login?" dialog moved into the welcome tour.
- Notes now grow with their text (up to about twice their size), so long thoughts stay readable instead of scrolling inside a small note.

### Fixed
- A finished note restored from a deleted room brings the room back; before, it was in no Archive and no Trash.
- Going back to a backup keeps notes that were in its Trash for 30 days more.
- A deleted room keeps its lock when it comes back, and search closes when other rooms are locked.
- The panel for a new room fits the window again.
- The end of a long line on a note is no longer cut off when the note is tilted.
- Changing the colour of the lights fades smoothly and no longer restarts their movement.
- No white strip beside the text of a note or on the leaf when the Mac always shows scroll bars.
- The moving lights use far less energy, and rest while another app is in front, the window is hidden or Low Power Mode is on.
- A notes file that cannot be opened is never overwritten; its notes come back when it can be read again.
- An unknown note colour no longer makes the whole file count as damaged, and a file from a newer version is backed up before it is changed.
- The leaf keeps your text when it could not be saved.
- The message about a damaged notes file stays until you dismiss it.
- Settings… in the menu bar opens on macOS 14 and later.
- A shortcut that another app already uses is reported in the menu bar and on the board.
- A reminder that cannot ring, because notifications are off, shows a crossed-out bell, and is scheduled once they are back on.
- A reminder more than 30 days ahead is refused with the real reason.
- The automatic tests on GitHub run again, on `macos-15`.
- Quitting right after ticking a note still files it.
- The room window, the leaf and the search window no longer follow you across desktops: each stays on the desktop where you opened it, can be dragged to another desktop like any normal window, and other desktops show your wallpaper.

### Known limits
- The app is not notarized, so macOS asks you to approve it once (System Settings → Privacy & Security → Open Anyway)
- Intel (x86_64) support is deprecated by newer macOS SDKs and may be dropped later
