<p align="center"><img src="assets/AppIcon-1024.png" width="140" alt="Cozy Quick-Note Desk app icon"></p>

# 🍃 Cozy Quick-Note Desk

A native macOS app that turns your thoughts into sticky notes pinned on a cork board, in a warm, softly lit **virtual study room**. Wooden desk, ivy, shelves of books, a glowing lamp and twinkling fairy lights. Every screen belongs to the same room.

> Press a shortcut from anywhere → a translucent **leaf** floats up → write your thought → it's pinned on your board. Tick the circle when it's done and it fades into the Archive.

**Capture instantly · save automatically · organize naturally · complete peacefully.**


## Screenshots

### Your board

Notes on a cork board, in a room that stays in the background. Click the board and it comes to the front.

![The study with a cork board, notes and a kitten on its cushion](screenshots/room-study.jpg)

![The board in front, with notes tied together by yarn](screenshots/board.jpg)

### Quick Capture

A leaf appears over any app. Write your thought, pin it, and go on.

![The leaf with a short note, over another window](screenshots/quick-capture.jpg)

### Rooms

Each room has its own boards, notes, light and window, and its own look.

![The list of rooms](screenshots/rooms.jpg)

| | |
|---|---|
| ![High-rise](screenshots/room-high-rise.jpg) **High-rise**: a whole city far below | ![Old library](screenshots/room-old-library.jpg) **Old library**: books up to the ceiling |
| ![Night train](screenshots/room-night-train.jpg) **Night train**: with the hills outside | ![Attic](screenshots/room-attic.jpg) **Attic**: a round window under the roof |
| ![Café corner](screenshots/room-cafe-corner.jpg) **Café corner**: a quiet street in the evening | ![Night studio](screenshots/room-night-studio.jpg) **Night studio**: hidden lights in any colour |

### Settings and Archive

![Settings, with the looks for a room](screenshots/settings.jpg)

![The Archive with finished notes](screenshots/archive.jpg)

*The pictures are put together from the app's own drawings, with example notes. Small things, such as the lettering, look a little different in the app.*

## Install

There is no ready-made download yet. Until then, you can build the app on your Mac (see [Requirements](#requirements)):

```bash
git clone https://github.com/Jenil-2711/QuickNote_app.git
cd QuickNote_app
./scripts/build_app.sh --install
```

A leaf appears in the menu bar and the shortcut works from any app.

## Features
- 🍂 **Leaf quick-capture**: global shortcut (default **⌃⌥N**, changeable in Settings) opens a transparent leaf to type on. `⌘↩` pins it, `Esc` leaves the text box, `Esc` again closes. Your draft is autosaved.
- 📌 **Cork board of sticky notes** in eight cozy stationery designs (spiral notebook, taped page, ring binder, perforated checklist with a chocolate bow, torn paper and more), decorated with little bear, gingerbread, cookie and cupcake stickers. Each new note gets one at random, in your choice of pastel colour, placed naturally on the board, tilted ±4° and draggable. Positions and tilt are remembered.
- 🌿 **One cohesive room**: the board, the Archive (index cards in a wooden frame), Settings and the leaf popup all share the same wood, paper and warm-light look.
- 🌗 **Day and night**: the light in the room follows the time, or stays the way you like it.
- ✨ **Working lights**: click the lamp, use the switches on the wall, or pick up the remote to colour the string of lights. Their colour reflects from the whole room.
- ✅ **Peaceful completion**: circular checkbox, green tick, gentle fade, then into the Archive. Restore it from there at any time.
- 🗑️ **Trash, undo and backups**: deleted notes can be brought back for 30 days, the last step can be undone, and the last 14 daily copies of your notes are kept on your Mac.
- 💾 **Safe storage**: one JSON file, atomic writes, damaged files set aside (never deleted). A file that cannot be opened is never overwritten, and a file from a newer version is backed up before it is changed.
- 🔒 **Private**: no accounts, no cloud, no network. The app never looks into other apps.
- 🧭 Menu bar icon keeps the shortcut alive after you close the main window.
- 🔎 **Search notes**: a second shortcut (default ⌃⌥F) opens a search window; type, choose with the arrow keys, press Return to jump to the note.
- 🔔 **Reminders**: a bell on each note sets a countdown or an exact time; macOS notifies you, and clicking the notification opens the note.
- ⭐ **Important notes**: a star keeps a note in front of the others and first in search.
- ☑️ **Checklists**: turn the lines of a note into tick boxes and back, for the whole note or only the lines you select.
- 🚪 **Rooms** with their own boards and notes, such as College and Private. Each has its own light, wall, desk and lock.
- 🌃 **Seven looks** for them: a warm study, a night studio with hidden light strips in any colour, a high-rise far above a city, an old library, a night train, an attic, and a café corner.
- 🗝️ **Encrypt your notes** and backups (AES-256). Nothing to type each day; your own random recovery key opens them on a new Mac. Off until you want it.
- 🔒 **Lock your notes** behind linen curtains. Touch ID or your Mac password opens them; off until you want it.
- ✂️ **Pin what you copied** in other apps with your own keys: words go to “Snippets”, addresses to “Links”. It asks first, and is off until you want it.
- ⚙️ **Settings with everything in one place**: light, window, sounds, kitten, boards, every shortcut and tips, behind the gear at the top or `⌘,`.
- 🧶 **Yarn**: tie notes that belong together with a string of red or natural wool.
- 📷 **Pictures on notes**: drag one in or press `⌘V`, on the board and on the leaf. Everything stays on your Mac.
- 🗂️ **Several boards**: for example Home, College and Ideas, as paper tabs on the board (`⌃⌘1` to `⌃⌘8`), each on cork, felt, linen, a chalkboard or a white pinboard.
- 🍂 **Seasons**: blossoms in spring, red leaves in autumn, a little snow in winter. They follow the calendar where you are.
- 🐱 **A kitten**, only if you say yes: it has a little house on the wall, comes when you ring for it, likes to be petted, plays on its cushion, sleeps at the window, and otherwise is quiet.
- ⏱️ **Focus timer**: a small clock on the desk shows how much of your round is left, and ends it softly.
- 🧱 **Walls**: cream, dark wood, brick, stars, hexagons with light behind them, or your own picture.
- 🪟 **A window with a view**: sea, mountains, hills, a city, a skyline, a street or your own picture, with the weather you choose. Nothing is looked up on the internet.
- 📋 **A board that rests and lifts**: smaller while you look at the room, large and in front when you click it (`⌥⌘B`).
- 🎧 **Sound in the room**: rain, fireplace, forest, sea and more, or your own music from your Mac. It plays on while you work in other apps.
- 🖼️ **Photo frames**: your own pictures on the shelves. The app keeps small copies on your Mac.
- 📚 **Named books**: the books on the shelf show what you want to read, are reading and have finished.
- 🪴 **Edit room**: arrange the lamp, the plant and everything else on the desk, or put things away.
- 🖱️ **Select many notes**: `⇧`-click or draw a box around them, then move, colour, star, archive or delete them together.
- 🔈 **Soft sounds**, off until you want them: a pin, a pencil tick and a rustle of paper.
- 🧹 **Tidy**: one button puts the board in order, by colour, date or importance, so that no note covers another, and Undo brings your own arrangement back.
- 📋 **Templates**: sixteen ready-made notes (shopping, daily plan, assignment, meeting and more), and any note can be saved as your own template.
- ✍️ **Formatting and links**: `⌘B` bold, `⌘I` italic, `- ` for bullet points, and `⌘`-click to open a web address.
- 📝 **Notes grow with their text**, up to about twice their size.
- 👋 **Welcome tour** for first-time users.
- ⌨️ **Keyboard and VoiceOver**: a Notes menu with shortcuts, `⌘]` / `⌘[` to switch notes and `⌥⌘` with an arrow key to move one.
- 🌙 **Runs silently**: starts quietly at login (optional), shows no Dock icon while you use the shortcut, and appears in the Dock only while the study-room window is open. A real quit is in the menu bar (Quit Completely).

## Requirements
macOS 13+, Xcode 15+ (or the Swift 5.9+ toolchain).

## Run
```bash
git clone https://github.com/Jenil-2711/QuickNote_app.git
cd QuickNote_app
swift run
```
Open the folder in **VS Code** with the Swift extension (`swiftlang.swift-vscode`) or open `Package.swift` in Xcode.

```bash
swift test                 # unit tests (storage, damaged file, failing disk, quit-while-typing…)
./scripts/build_app.sh     # builds dist/Cozy Quick-Note Desk.app
```

## Project layout
```
Package.swift
Sources/CozyQuickNoteDesk/
  App/            entry point, app delegate, constants
  Models/         notes, boards, rooms, looks, seasons, the kitten, and their rules
  Storage/        the notes file (atomic, damage-safe), backups, encryption, pictures, templates
  Managers/       NoteManager (the app's "brain"), the lock, the light, the window, sounds
  Search/         note search and its window
  Reminders/      reminder picker, timing, macOS notifications
  Onboarding/     welcome tour
  QuickCapture/   global hotkey, transparent leaf panel and view, draft autosave
  Theme/          palette, fonts, wood and paper surfaces, push-pin, buttons
  Views/
    Room/         the room and its light, weather, kitten, rooms, curtains
    Board/        cork board screen, sticky notes and their shapes
    Archive/      index-card archive
    Settings/     settings window
    Shared/       resource loading
  Resources/      room*.jpg, window_glass.png, wall_*, view_*.jpg, weather_clouds.png, board.jpg, board_*.jpg, item_*.png, season_*, cat_*.png, front_*.png, light_*.jpg, book_titles.txt, wood.jpg, paper.jpg, leaf.png, note_*_paper.png / note_*_deco.png, curtain_*.png, small_*.jpg, <look>_* (studio, highrise, library, train, attic, cafe), sound_*.wav, ambient_*.wav
Tests/            XCTest suites
scripts/          generate_*.py (artwork and sounds), studio_lib.py, season_lib.py, prepare_icon.py, build_app.sh
docs/             DESIGN.md
```

## About the artwork
There are **no photographs** in this repository. The room, wood, cork, paper, sticky notes and leaf are rendered by the Python scripts in `scripts/`, so they can be changed and reproduced. The one exception is the **app icon**, which was created with an AI image tool (Gemini) and then cut out and placed on Apple's icon grid by `scripts/prepare_icon.py` (the earlier cork-and-leaf icon is still drawn by `scripts/generate_icon.py`). To regenerate the code-drawn artwork:

```bash
pip install pillow numpy
python3 scripts/generate_assets.py   # room.jpg, wood.jpg, paper.jpg + layout constants
python3 scripts/generate_boards.py   # the other backgrounds for a board; after generate_assets.py
python3 scripts/generate_seasons.py  # the leaves of each season; after generate_assets.py
python3 scripts/generate_views.py    # the other walls, and what is seen through the window
python3 scripts/generate_cat.py      # the kitten and its house (takes a minute)
python3 scripts/generate_leaf.py     # leaf.png
python3 scripts/generate_notes.py    # the 8 sticky-note designs
python3 scripts/generate_sounds.py   # the soft sounds and the ambient ones
python3 scripts/generate_studio.py   # the Night studio and the stars; after all of the above
python3 scripts/generate_highrise.py # the other looks; after generate_studio.py
python3 scripts/generate_library.py
python3 scripts/generate_train.py
python3 scripts/generate_attic.py
python3 scripts/generate_cafe.py
python3 scripts/generate_curtains.py # the curtains of the lock
```
Want a different mood? Edit the colours and object positions in `scripts/generate_assets.py`, then run all of these again in this order: the seasons, the boards and the other looks are made from its pictures. The cork-board position and light positions are exported to Swift automatically.

## Customising
- **Shortcut:** change it in Settings (the gear at the top, or ⌘,): click the shortcut, then press the keys you want.
- **Palette and fonts:** `Theme/Theme.swift`.
- **Room:** `scripts/generate_assets.py`.
- **Note designs:** `scripts/generate_notes.py` (paper layout, stickers, and where text may be written).

## Roadmap
- [x] Foundation, note engine, autosave
- [x] Quick capture (leaf), menu bar, shortcut
- [x] Virtual study room, cork board, shaped notes, dragging
- [x] Completion, archive, restore
- [x] App icon, `.dmg` and release build
- [x] Search, reminders, important notes, welcome tour, accessibility

What comes next is in [`improvements/ROADMAP.md`](improvements/ROADMAP.md).

## Project history

This project keeps improving. Every change, bug and lesson is written up in [`improvements/`](improvements/).

## Contributing

Ideas and bug reports are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md); the history of every change is in [`improvements/`](improvements/).

## License
MIT
