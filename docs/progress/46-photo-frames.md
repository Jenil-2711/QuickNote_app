# 46. Photo frames

**Kind:** Feature

## Goal
The two frames on the shelves showed the same leaf. They should hold your own pictures.

## How it works
- Click a frame and choose a picture. **Fill the frame** lets you drag and zoom to choose the part you see; **Whole photo** shows all of it with a cream border. It is never stretched.
- "Leaf picture" takes the photo out again.

## Design choices
- The app keeps its own copy, at most 1200 pixels long, in a `Photos` folder beside the notes. So the frame still works when the original moves, and the place and time in the photo's file are not kept. Originals are never changed or deleted.
- Leaves hang in front of the frames. To find out what is in front, `generate_assets.py` draws the room twice more, with the frames plain white and plain black: whatever does not change is in front. The photo is painted first and that layer over it.
- The photo becomes part of the finished picture of the room, so it is lit like everything else and costs no energy.
- The two strings of lights that hung across the frames and the books now hang beside them.

## Limits
- The photos are not part of the daily backups.

## How it was checked
Unit tests put photos of any shape into frames of any shape and check that they are never stretched and never leave a gap. Painting tests check that a photo appears in its frame and nowhere else, and that a file that is no picture is refused.

## What was learned
Drawing something twice, on white and on black, is the simplest way to cut out exactly what stands in front of it.
