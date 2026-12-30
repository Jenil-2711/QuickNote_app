# 48. Sound in the room

**Kind:** Feature

## Goal
Rain on the window or a fire in the corner makes a room to work in.

## How it works
- The music note at the top opens a panel with six sounds: **rain, rain on a window, fireplace, forest, sea and night**, and a volume.
- **My music** plays songs you choose: one, several or a whole folder. They stand in a list with a search field; click one to play it. After it comes the next by name. Buttons for back, pause and next stand above the list, and the media keys of the Mac and of headphones work too.
- One thing plays at a time. Changing it fades from one to the other.

## Design choices
- **Silent when the app starts**, also when it was on the last time.
- It plays on while you work in other apps or minimise the room, and stops when you close the room. The first version rested in other apps, which was wrong: music is for while you work.
- The media keys and Control Center are used only for your own music, and only from the first time it plays, so other players keep them until then.
- The six sounds are made by `scripts/generate_sounds.py`. Each is a circle of 24 seconds, so there is no gap when it begins again.
- **Your music stays yours.** The app remembers only where the songs are and plays from there. Songs are never copied into the app, changed or sent anywhere, and none belong in this repository: released music may not be shared without permission.
- A café was tried and left out, because made-up voices do not sound like people.

## How it was checked
Unit tests cover when it may be heard, choosing songs and folders, next, back and pause with real files, the order of songs, readable titles, and that every sound is there and long enough. How it sounds was judged by the author from samples before anything was built.

## What was learned
For anything that is heard or seen, send a sample first and build second.
A window that asks for a folder shows songs in grey, which looks broken. It is better to accept both.
