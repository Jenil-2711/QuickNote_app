# Design notes

**Philosophy:** capture instantly, save automatically, organize naturally, complete peacefully.

**Quiet by default:** the app must never disturb. Every feature is measured against this: no sound or
movement that was not asked for, nothing that pulls the eye while you work in another app, nothing that
glows in a dark room, and next to no energy used when you are not looking at it.

**Visual identity:** a warm, cream-and-beige study room with natural wood, living plants, books and
fairy lights. Every component (top bar, board, archive, settings, leaf popup, confirmation card)
uses the same wood and paper materials from `Theme/`, so nothing looks like a stock Mac window
dropped in front of a picture.

| Decision | Choice | Why |
|---|---|---|
| Platform | Native macOS, Swift + SwiftUI | Light, fast, offline, can use global shortcuts and the menu bar |
| Storage | One JSON file in Application Support, encrypted if you like; pictures, backups and templates beside it | A notes app holds hundreds of notes, not millions; atomic writes make crashes safe |
| Global shortcut | Three (quick capture, search and, if you switch it on, pin what you copied), changeable in Settings, registered with Carbon `RegisterEventHotKey` | No helper app, no permissions, instant |
| Quick capture | Translucent leaf panel | Playful, distinct from the board's sticky notes |
| Artwork | Rendered by Python scripts, committed as JPG and PNG (the app icon is the exception, see [DEVELOPMENT.md](DEVELOPMENT.md)) | No licensing issues, reproducible, tweakable |
| Note placement | Random spot on the cork board, far from other notes; stored as fractions of the board | Looks naturally filled and survives window resizing |
| Notes | Eight stationery designs (paper layer tinted by the note colour + untinted tape, bow and sticker layer), tilted -4°…+4° | Cozy, varied look; the colour picker still works on every design |
| Light | Evenly lit room × light maps, painted into one picture only when the light changes; Core Animation moves the bulbs | One set of artwork serves day, night and every colour, and moving lights cost little |
| Deleting | To the Trash for 30 days, with Undo | Mistakes are easy to take back |
| Checklists | Marks (☐ ☑) in the text itself, drawn as boxes | The notes file keeps its format, and any version of the app can read it |
| Formatting | `**bold**`, `_italic_` and `- ` in the text; the marks show only while the cursor is on them | Same reason as checklists |
| Completion | Tick, fade, move to Archive | Completing never deletes |
| Privacy | No account needed. With one, the notes are in the Google Drive of their owner, never on a server of this project | Nobody has to trust the maker of the app |
| Several Macs | Each Mac writes only its own file and reads those of the others; the parts of a note are merged separately, and both versions of its words are kept when they differ | No Mac can overwrite what another one wrote |

## Data safety
- Add / delete / complete / restore: saved immediately. Edits and moves: saved ~0.5 s after you stop. Saved again on quit.
- The first change each day copies the file into `Backups/` first; the newest 14 copies are kept.
- Writes are atomic (temp file, then swap).
- A damaged file is renamed `notes.damaged-<timestamp>.json`, never deleted, and a warning tag is shown.
- A file that cannot be opened is never replaced: it is tried again before each save, and moved aside as `notes.unreadable-<timestamp>.json` only when there are new notes to write.
- A file from a newer version is copied to `notes.version<n>-backup-<timestamp>.json` before the first save.
- If the leaf's note cannot be saved, the leaf stays open and keeps the draft.
- If saving fails the text stays in the app, a warning appears, and the next change retries.

## Keyboard
- `⌃⌥N` anywhere: open the leaf. `⌘↩` pins. `Esc` leaves the text box; a second `Esc` closes the leaf.
- `⌃⌥F` anywhere: search.
- `⌘]` and `⌘[` go to the next and previous note; `⌥⌘` with an arrow key moves the note you are writing in.
- `⇧`-click selects notes, `⇧⌘A` selects all; Backspace moves the selected ones to the Trash, `Esc` clears the selection.
- `⌘B` and `⌘I`: bold and italic. `⌘`-click opens a link.
- `⌘K` ticks the line you are writing in; `⇧⌘K` gives it a tick box or takes it away.
- `Esc` inside a board note stops the blinking cursor; clicking the empty wall or board does too. `Esc` again lowers a lifted board.

## Deliberately left out
iOS/iPadOS, sharing, collaboration, attachments other than one picture for each note, tags, AI, statistics.
