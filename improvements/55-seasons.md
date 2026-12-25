# 55. Seasons

**Kind:** Feature

## Goal
A room that lives through the year with you.

## How it works
- The ivy has blossoms in **spring**, is deep green in **summer**, wet and fresh in the **monsoon**, red and gold in **autumn**, and carries a little snow and berries in **winter**.
- The two small plants become tulips, sunflowers, a fern, pumpkins or a little fir tree.
- It follows the calendar. The panel behind the cloud also lets you stay in one season, or switch seasons off.

## Design choices
- **Where you are** decides the calendar: India and its neighbours have a monsoon, and in the south the seasons are the other way round. The app reads only the **time zone of the Mac**, which follows you when you travel. That needs no permission, no internet and no exact location.
- Nothing new takes up space: every leaf stays in its place, and two plants that were there already change.
- The view, the weather and the light stay as you chose them.
- The room is drawn once more for each season, and only what is different is kept: the upper part of the pictures, and the books on the desk.

## How it was checked
Unit tests go through the year in Europe, India and Australia. Painting tests check that the leaves change and the desk does not.

## What was learned
A time zone says enough about a place to know its seasons. Asking for the exact location would have been more than the feature needs.
