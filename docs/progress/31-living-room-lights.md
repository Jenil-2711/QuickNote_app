# 31. A room with working lights

**Kind:** Feature

## Goal
The room was one flat picture with its light painted in. It should follow the day, and its lights should be switched, dimmed and coloured.

## How it works
- The script now draws the room evenly lit, each desk item as its own picture, and three **light maps** that say how far daylight, the lamp and the string of lights reach. The app colours the maps, adds them up and multiplies the room by the result, so a coloured light reflects from the walls, ivy, shelves and desk.
- **Time of day:** the light follows the clock, with dawn and sunset, or stays at day or night, or matches the light or dark look of macOS.
- **Lamp and switches:** click the lamp, or the switches on the wall. Right-click the lamp to dim it.
- **Remote:** a remote on the desk opens a panel with brightness, nine colours or any other, four modes (twinkle, steady, slow blink, colour flow) and speed. A Room menu has the same switches for the keyboard.
- **Desk:** nothing stands in front of the board any more, no leaf or notebook is cut off, and items stand apart.

## Design choices
- Notes are drawn over the light, so they stay just as readable at night.
- The quickest blink takes 2.5 seconds. With Reduce Motion the lights stay still.
- Times are fixed (night from 20:30 to 5:00), so the app does not need to know where you are.
- The old "Twinkling fairy lights" choice is kept.

## How it was checked
Unit tests in `RoomLightingTests` cover the light through the day, the modes, remembered choices, and that nothing covers the board. The look was checked by doing the same sums in Python. The app itself needs checking on a Mac, including how much energy the moving lights use.

## What was learned
Paint what a thing is, and calculate the light that falls on it.
