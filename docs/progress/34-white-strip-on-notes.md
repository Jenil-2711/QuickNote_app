# 34. A white strip on every note

**Kind:** Bug fix

## What happened
A white strip stood beside the text of every note, by day and by night. It was found by using the app on a real Mac.

## Cause
It was an empty scroll bar. macOS shows scroll bars all the time when a mouse is connected or when System Settings says so. Since the windows keep a light look in Dark Mode (iteration 27), that bar was drawn white.

## Fix
The text boxes on the notes and on the leaf no longer show a scroll bar. Notes grow with their text, and a very long text can still be scrolled with the trackpad, the mouse wheel or the arrow keys.

## How it was checked
A unit test puts a text box into the "always show scroll bars" setting and looks for the bar. The look needs checking on the Mac where it was seen.

## What was learned
Test with "Show scroll bars: Always", not only with the setting of the Mac at hand.
