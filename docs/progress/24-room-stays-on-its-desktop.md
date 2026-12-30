# 24. The room window follows you across desktops

**Kind:** Bug fix (third attempt)

## What happened
With the room window open on desktop 1, swiping to desktop 2, 3 and 4 showed the same window on every one of them. It covered other windows on the way: an email open on desktop 2 ended up buried under the notes. The window also could not be dragged to another desktop.

## First attempt (did not work)
The window was given `[.managed, .moveToActiveSpace]`, on the idea that "move to active space" meant "open on the desktop I am on". In fact `.moveToActiveSpace` tells macOS to pull the window to whichever desktop is active every time the app is activated. So the window followed you, and the flag made it behave as if it could not be moved by hand.

## Second attempt (not enough on its own)
The room window was changed to `[.managed]` only. The symptom stayed, because the room window was not the only window that followed you.

## Third attempt: the leaf and the search window
Both small windows used `.canJoinAllSpaces`, which puts a window on every desktop at once. They also float above all other windows and do not hide when you click elsewhere. So a leaf or search window that was left open sat on top of Chrome on every desktop, and could not be dragged to another desktop because it already was on all of them. Both now use `.moveToActiveSpace`: when you summon one with its shortcut or the menu bar, it appears on the desktop you are on, and it then stays on that desktop.

## Fix
The room window now uses `[.managed]` only: an ordinary window that belongs to one desktop. It stays there while you swipe, other desktops show your wallpaper, and you can drag it to another desktop yourself. It is set when the window is created and again each time it is shown. The leaf and search windows still appear on the desktop you are on when summoned, but no longer follow you afterwards.

One consequence: if the room is open on desktop 1 and you open it from the menu bar or search while on desktop 3, macOS takes you to desktop 1, where the window lives. That is how ordinary apps behave. To have it on desktop 3, drag it there.

## How it is checked
By hand: open the room on desktop 1, swipe to desktops 2, 3 and 4 (it must be absent, only the wallpaper), drag the window to another desktop (it must move and stay), and open it from the menu bar while on a different desktop (it must take you to its desktop). Window placement across desktops cannot be covered by a unit test.

## If it still follows you
Right-click the app's Dock icon while the room is open and check Options → Assign To. It must not say All Desktops. macOS remembers that choice per app and it overrides the code, and a window assigned to all desktops also cannot be dragged to another one.

## What was learned
A flag's name is a promise, not a proof. Read what a flag really does before relying on it. And when a fix does not change what you see, look for every window the app can show, not only the one you assumed.
