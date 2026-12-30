<p align="center"><img src="assets/AppIcon-1024.png" width="130" alt="Cozy Quick-Note Desk app icon"></p>

<h1 align="center">Cozy Quick-Note Desk</h1>

<p align="center">Had a thought, but don't want to break your flow?<br>Press a shortcut, write it on a leaf, and it's pinned to a cork board in your cozy study room.</p>

<p align="center"><b>For macOS 13 and later · Free and open source · No account needed</b></p>

<p align="center"><a href="https://github.com/Jenil-2711/QuickNote_app/releases/latest"><img src="assets/download.svg" width="264" alt="Download for Mac"></a></p>

<p align="center">
<a href="https://github.com/Jenil-2711/QuickNote_app/releases/latest"><img src="https://img.shields.io/github/v/release/Jenil-2711/QuickNote_app?label=version&color=6f9a63" alt="Newest version"></a>
<img src="https://img.shields.io/badge/macOS-13%2B-8a5a3c" alt="macOS 13 or later">
<img src="https://img.shields.io/badge/Swift-5.9-d9874a" alt="Swift 5.9">
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-c9a94f" alt="MIT license"></a>
</p>

![The study with a cork board, notes and a kitten on its cushion](docs/pictures/room-study.jpg)

<p align="center"><a href="#watch-it-in-one-minute">Video</a> · <a href="#install">Install</a> · <a href="#everything-it-can-do">Features</a> · <a href="#rooms">Rooms</a> · <a href="#the-same-notes-on-every-mac">Every Mac</a> · <a href="#how-its-built">How it's built</a></p>

## How it works
1. Press **⌃⌥N** in any app. A leaf floats up.
2. Write your thought and press **⌘↩**. It's pinned to your board, and you go on with what you were doing.
3. Tick the note when it's done. It fades into the Archive.

## Watch it in one minute

[![The video: a glowing leaf with a play button, and the words "Three keys. A leaf comes up."](docs/pictures/video.jpg)](docs/video/cozy-intro-1080p.mp4)

*60 seconds with sound, 40 MB. If GitHub does not play it, choose Download. The voice is made by a computer (Kokoro).*

## Install
1. **[Download](https://github.com/Jenil-2711/QuickNote_app/releases/latest)** the `.dmg`, open it, and drag the app into Applications.
2. Open the app. The first time, macOS says that it cannot check it: open **System Settings → Privacy & Security** and click **Open Anyway**. You do this once. Apple checks only apps of paying developers, and this one is free.

A leaf appears in the menu bar, and the shortcut works from any app.

<details>
<summary><b>Or build it yourself</b></summary>

You need macOS 13 or later and Xcode 15 or later.

```bash
git clone https://github.com/Jenil-2711/QuickNote_app.git
cd QuickNote_app
./scripts/build_app.sh --install
```

</details>

## Everything it can do

![A cork board with the app in the middle and all features around it, tied to it with red yarn: catching thoughts, writing, boards, search and reminders, rooms, light and window, privacy and the same notes on every Mac, the desk, the kitten and sounds, and the Mac](docs/pictures/features.jpg)

Each of them in words: **[All features](docs/FEATURES.md)**

## Rooms

Each room has its own boards, notes, light and window, and its own look. The first picture shows the **Study**; here are the other six.

| | |
|---|---|
| ![High-rise](docs/pictures/room-high-rise.jpg) **High-rise**: a whole city far below | ![Old library](docs/pictures/room-old-library.jpg) **Old library**: books up to the ceiling |
| ![Night train](docs/pictures/room-night-train.jpg) **Night train**: with the hills outside | ![Attic](docs/pictures/room-attic.jpg) **Attic**: a round window under the roof |
| ![Café corner](docs/pictures/room-cafe-corner.jpg) **Café corner**: a quiet street in the evening | ![Night studio](docs/pictures/room-night-studio.jpg) **Night studio**: hidden lights in any colour |

## More pictures

<details>
<summary><b>The leaf, over another window</b></summary>

![The leaf with a short note, over another window](docs/pictures/quick-capture.jpg)

</details>

<details>
<summary><b>The board in front, with notes tied together by yarn</b></summary>

![The board in front, with notes tied together by yarn](docs/pictures/board.jpg)

</details>

<details>
<summary><b>The list of rooms</b></summary>

![The list of rooms](docs/pictures/rooms.jpg)

</details>

<details>
<summary><b>Settings</b></summary>

![Settings, with the looks for a room](docs/pictures/settings.jpg)

</details>

<details>
<summary><b>The Archive</b></summary>

![The Archive with finished notes](docs/pictures/archive.jpg)

</details>

*The pictures are put together from the app's own drawings, with example notes. Small things, such as the lettering, look a little different in the app.*

## The same notes on every Mac

![The login page: a kitten at the window at night, a glowing leaf, and notes that fly up from it](docs/pictures/login.jpg)

Only if you want to: sign up with Google, and your notes, boards, rooms and pictures are the same on all your Macs. They are kept in a hidden folder of **your own** Google Drive, which only this app can open. Nobody else has them, not even the maker of this app.

Without an account, the app works in just the same way, and nothing leaves your Mac. More in [Privacy](docs/PRIVACY.md).

## How it's built

![A drawing: the leaf, the search and the room ask the NoteManager, which saves the notes file and its backups. With an account, the SyncKeeper and GoogleLogin join in, with your own Google Drive and a small helper that only sends the code](docs/pictures/how-it-is-built.png)

Swift and SwiftUI, without any packages from others. The artwork comes from Python scripts, and more than 460 tests watch over your notes.

## Read more

| To use it | To build it | About the project |
|---|---|---|
| [All features](docs/FEATURES.md) | [Development](docs/DEVELOPMENT.md) | [Progress](docs/progress/): every change, bug and lesson |
| [Privacy](docs/PRIVACY.md) | [Design](docs/DESIGN.md) | [Roadmap](docs/progress/ROADMAP.md) |
| [Report a problem privately](.github/SECURITY.md) | [Wireframes](docs/wireframes/) | [Changelog](CHANGELOG.md) |
| [Ideas and bugs](https://github.com/Jenil-2711/QuickNote_app/issues) | [Contributing](.github/CONTRIBUTING.md) | [MIT license](LICENSE) |
