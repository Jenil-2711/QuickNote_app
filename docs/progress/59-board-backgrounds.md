# 59. Board backgrounds

**Kind:** Feature

## Goal
Let each board look like what it is for.

## How it works
- Cork, dark cork, green felt, chalkboard, linen and a white pinboard. Choose one in the panel of a board, or with a right click on the board or its tab.
- Every board has its own. Until you choose, a board is cork, as before.
- Also in this update: after you say goodbye to the kitten, a message says how to have one again, and it can come back with the same colour, bow and name.

## Design choices
- Only the surface changes. The wooden frame is the same picture, so that every board stands in the room in the same way.
- A background is painted in the light of the room like the cork. The white one is dark at night too.
- The chalkboard was wiped in arcs of every size, and the threads of the linen change only a little, because regular traces look like stripes from far away.
- The notes file mentions a background only when it is not cork.

## How it was checked
Painting tests compare the frame, the surface by day and by night, and the colours. Unit tests cover saving, and a background that this version does not know.

## What was learned
A texture must be looked at twice: close up, and as small as it is in the room.
