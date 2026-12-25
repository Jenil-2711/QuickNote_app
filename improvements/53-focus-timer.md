# 53. Focus timer

**Kind:** Feature

## Goal
Work for a set time, then take a break, without an alarm that startles you.

## How it works
- A small wooden clock stands on the desk. Click it to choose 15, 25, 45 or 60 minutes, or any time up to three hours, and start.
- The green part of its face is the time that is left; 60 minutes are the whole round. A break is blue.
- At the end there are **two soft notes**, a small message, and a still glow around the clock until you come back. The sound can be switched off.
- In another app you can have a silent notification. It is off at first.
- Start, pause and stop are in the Room menu too (⌥⌘T starts).

## Design choices
- The break does not start by itself, and neither does the next round.
- The clock remembers **when it ends** instead of counting, so it stays right while the Mac sleeps, the room is closed or the app is started again.
- The panel shows how many rounds you finished today. Nothing older is kept: there are no scores.
- The clock is a thing on the desk like the others: it can be moved and put away.
- Its face is drawn again four times a minute, which costs next to nothing.

## How it was checked
Unit tests run rounds with a clock of their own: ends, pauses, sleep, a new day, and a restart of the app.

## What was learned
A glow that is larger than its clock made the whole view larger, and moved the time off the face. Decoration belongs in an overlay, which never changes a size.
Remembering a moment is simpler and safer than counting seconds.
