# 62. Snippets and links

**Kind:** Feature

## Goal
Keep something you read in another app without opening the leaf and pasting it.

## How it works
- Switch it on in **Settings > Shortcuts** and choose your own keys.
- Copy words or the address of a page with `⌘C`, then press the keys. A small sheet asks "Pin this?"; Return pins, Esc does not.
- Words go to **Snippets**, with the page they come from when the browser wrote it down. An address goes to **Links**.
- These two boards have long strips, newest first. A click on a link opens it in the browser. Strips can be ticked, searched, archived and restored like notes.
- Each of the two boards exists only while something is on it.

## A step back
The first version read the selected words directly from the other app. macOS allows that only together with everything else: every window, every key, all data. That is far more than this feature needs, and a mistake in the app would have opened all of it. It was removed before it was published. Copying first is one more key, and needs no permission at all.

## A mistake on the way
When the last strip left, its board left too, and the board behind it was drawn with the size that belonged to the one that was gone: all notes were suddenly too large. The size is now looked up for the board that is seen, instead of being copied when a board is chosen. You also return to the board you came from, not always to the first one.

## Keeping it private
- It is off until you switch it on. The app reads only what was copied, only when the keys are pressed, and saves nothing before you say yes.
- What a password manager copied is not read.
- Only addresses of the web are kept and opened, never files or addresses that start other apps.
- Nothing is loaded from the internet. A link without a name gets one from its address: ".../wind-turbines" is "Wind turbines".
- A test searches the whole source for ways to look into other apps, to press keys or to use the internet.

## Design choices
- The room does not change its board when something is pinned, because you are in another app.
- The same page again is not a second strip: it moves to the top.

## How it was checked
Unit tests cover what is a snippet and what is a link, addresses that are refused, passwords, boards that come and go, the last board for notes, search, archive, and a disk that cannot be written.

## What was learned
Ask what a permission allows, not only what it is wanted for. If the two are far apart, look for another way.
