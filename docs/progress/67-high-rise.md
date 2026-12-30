# 67. The High-rise

**Kind:** Feature

## Goal
A room far above a city: open and wide where the Night studio is dark and close.

## How it works
- Choose it for a new room, or in **Settings > Room and light**. A room that still has its plain wall gets the big window with the new view; a wall or view you chose yourself stays.
- The view, **Skyline**, changes with the hour: a bright day, the sun behind the towers in the evening, thousands of windows at night. It can be chosen in every room, and rain, snow and fog work outside it.
- Without a window this room has a wall of concrete.
- Light strips run along the ceiling, under the shelves and along the window, in the colour of the remote.
- There is no ivy, so the seasons do not change it.

## How it is made
`scripts/generate_highrise.py` paints the room with the tools of `generate_studio.py`. The city is drawn in rows of houses from the horizon to right below the window; the haze of distance, not size alone, makes it look high. It does not show a real city.

The light of each look is now one short list of numbers in `RoomStyle`, so that the next look needs pictures and one line.

At sunset the room is already full of light, and with lamp and strips on top the desk turned yellow-green. Lamps now get weaker the brighter it is outside, as in real life. This helps the Night studio too.

## How it was checked
The tests for the Night studio now go through all looks: the size of every picture, and that no colour of light reaches its limit. New ones cover the view by day and night, the steel frame, and that your own view stays.
