# 52. Other walls

**Kind:** Feature

## Goal
Not every room has a cream wall. The wall behind the board should be yours to choose, like the view.

## How it works
- The cloud at the top opens the panel with **Walls** (cream, dark wood, hexagons, brick, your own picture) and **Window views**.
- The light behind the **hexagons** has the colour and brightness of the string of lights, and goes out with the LED switch.

## Design choices
- The hexagons never blink or chase with the lights: a whole wall that blinks would disturb. In Colour flow they change slowly with them.
- The lines of light between the panels are soft, so they do not pull the eye away from the notes.
- A wall is lit like everything else in the room: by daylight, the lamp, the string of lights and the candle. Only a view through the window has its own light.
- The same trick as for the window: the generator draws the room once more without any wall, and the app adds the chosen one where it is missing. Shadows of shelves and leaves fall on every wall.
- Your picture on the wall and your picture in the window are kept apart, so you can switch between them.

## How it was checked
Painting tests check that each wall is seen behind the things in the room only, and that the hexagons shine in the colour of the lights but stay calm at night.

## What was learned
Once the room could be drawn without its wall for the window, other walls needed almost no new code.
