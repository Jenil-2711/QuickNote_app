# Development

How to build the app, where things are, and how the artwork is made. The ideas behind it are in [DESIGN.md](DESIGN.md).

## Build and run
macOS 13 or later, and Xcode 15 or later (or the Swift 5.9+ toolchain).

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
docs/             FEATURES.md, DEVELOPMENT.md, DESIGN.md, PRIVACY.md, RELEASING.md
  progress/       the story of every change, the lessons and the roadmap
  wireframes/     simple drawings of every screen
  pictures/       the pictures in the README
  video/          the film
server/           sends the code to a new email address (Vercel); it stores nothing
```

## About the artwork
There are **no photographs** in this repository. The room, wood, cork, paper, sticky notes and leaf are rendered by the Python scripts in `scripts/`, so they can be changed and reproduced. The one exception is the **app icon**, which was created with an AI image tool (Gemini) and then cut out and placed on Apple's icon grid by `scripts/prepare_icon.py` (the earlier cork-and-leaf icon is still drawn by `scripts/generate_icon.py`). The logo of Google on the login buttons belongs to Google and is used as its rules ask. To regenerate the code-drawn artwork:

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
python3 scripts/generate_login.py    # the scene of the login page
```
Want a different mood? Edit the colours and object positions in `scripts/generate_assets.py`, then run all of these again in this order: the seasons, the boards and the other looks are made from its pictures. The cork-board position and light positions are exported to Swift automatically.

## The login
- `Storage/GoogleLogin.swift` is the only file that uses the internet; a test makes sure of it.
- `Storage/SyncDocument.swift` puts the notes of several Macs together, and `Managers/SyncKeeper.swift` decides when.
- To look at the login pages without Google and without your notes: choose **Quit Completely**, then start the app with `COZY_TRY_LOGIN=1`. The code is `123456`.
- `server/` runs on Vercel with four variables: `CODE_SECRET` (at least 32 random letters), `GOOGLE_CLIENT_ID`, `MAIL_ADDRESS` and `MAIL_PASSWORD`. Its tests: `cd server && node --test`.
- For a copy of your own, put your own client id and address into `Storage/GoogleWords.swift`.

## Customising
- **Shortcut:** change it in Settings (the gear at the top, or ⌘,): click the shortcut, then press the keys you want.
- **Palette and fonts:** `Theme/Theme.swift`.
- **Room:** `scripts/generate_assets.py`.
- **Note designs:** `scripts/generate_notes.py` (paper layout, stickers, and where text may be written).
