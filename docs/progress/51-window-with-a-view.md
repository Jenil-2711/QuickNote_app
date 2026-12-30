# 51. A window with a view

**Kind:** Feature

## Goal
A room feels more like a place when you can look out of it. The wall behind the board should become a window, with a view and weather you choose.

## How it works
- Click the cloud at the top, or the window itself: **sea, mountains, hills, city** or **your own picture**. The cream wall stays until you choose one.
- **Weather:** clear, cloudy, rain, storm, snow, fog or autumn wind. The movement can be switched off.
- The view follows the light in the room: day, sunset and night. "Always sunset" is a new choice.
- Click the lantern on the right shelf to light a **candle**.

## Design choices
- **You choose the weather.** Nothing is looked up, so the app needs no internet and no location.
- Storms have no lightning, and at night the view is dark, so nothing flashes or glares.
- The generator draws the room twice more, with white and with black glass. That gives the room without its wall and a picture of how much of the glass is free. The app lights the room, then adds the view where the glass is: shelves, ivy, books, photos and the things on the desk stay in front of it.
- Views are drawn by `scripts/generate_views.py`. The mountains are a landscape of 900 by 2400 heights with slopes, snow, shadows and a low sun.
- Rain, snow and leaves are one still picture each, made of tiles. Core Animation moves it by one tile, again and again. The app paints it once and then does nothing, and it stops while another app is in front, the window is hidden or Low Power Mode is on.
- Your own picture is copied (at most 2400 pixels long) into the `Photos` folder beside the notes, without the place and time of the photo.

## Also fixed
The end of a long line on a tilted note could be cut off. The lines were as wide as the box around the tilted text, which is wider than the paper. Now the note itself says how wide its writing area is.

## How it was checked
Unit tests check that the sky changes smoothly through the day, that nothing glows at night and that the weather covers the window. Painting tests check that the view is seen through the glass only. A test on GitHub measures the energy of each weather.

## What was learned
Adding light to a black pane is simpler than cutting everything in front of it out by hand, and shadows on the glass come for free.
