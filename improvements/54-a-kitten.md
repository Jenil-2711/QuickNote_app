# 54. A kitten

**Kind:** Feature

## Goal
A companion in the room that is cute and keeps you company, but never disturbs you.

## How it works
- The app asks once: **"Would you like a companion?"** After a yes you choose one of eight colours, a bow and a name. After a no there is no kitten and no house; the Room menu can still bring one.
- Its **house** hangs on the wall at the left, with its name on the sign. **Ring the bell** under it (⌥⌘R) and the kitten comes out, over a small step and across the desk, and sits with you.
- **Click** it to pet it: it closes its eyes, and once in five or six times it meows softly.
- **Press and hold** it, and it walks home.

## Design choices
- It walks only when you ask it to. Otherwise it breathes, blinks, and falls asleep after a few minutes, sooner while the focus timer runs. It is never hungry or sad.
- The house hangs on the only piece of wall beside the window, so it covers no view. The light switches make a little room for it.
- There is no purring: the author tried the sound and preferred silence.
- The kitten is drawn hair by hair by `scripts/generate_cat.py`: every part is a shape with a map of colours and a direction in which its hairs grow. All poses of one colour are on one sheet. The bow is white and gets its colour in the app.
- The pictures are painted once for each light. Core Animation does the breathing, blinking and walking, and nothing moves while another app is in front.
- With Reduce Motion the kitten does not walk; it is simply there.

## How it was checked
Unit tests check the way to the desk and back, that it moves without jumps, how often it meows, that the house covers no view, and that it rests when nobody is looking. The author chose the look from several drawings before anything was built.

## What was learned
The first kitten was round and plain, and not liked. Photos of what someone finds cute say more than any description.
