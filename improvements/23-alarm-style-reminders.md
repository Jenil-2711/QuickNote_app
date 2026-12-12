# 23. Reminders set like an alarm

**Kind:** Feature (a rethink of iteration 22)

## What was wrong
The first reminder picker offered four fixed choices: in 1 hour, this evening, tomorrow morning, next Monday. Real reminders are not like that: "in 10 minutes", "in 2 hours", "in 30 seconds to test it", "at 7:45 on Friday". A fixed list made the feature far less useful than it looked.

## The new picker
It works like the alarm and timer in a clock app, with two modes:
- **In**: a countdown. Hours, minutes and seconds are three fields with steppers, so any amount works: 10 seconds, 10 minutes, 2 hours, even 90 minutes. Quick buttons add time (+1 min, +5 min, +10 min, +30 min, +1 hr), and Clear starts again.
- **At**: an exact date and time, picked with stepper fields.
- A live line under it says exactly when it will ring and how long that is from now ("Rings Today 3:42 PM · in 10 min"), and the Set button stays disabled for a time that is too soon (under 3 seconds) or in the past.

## What changed underneath
- **Short reminders are exact to the second.** Anything an hour or less away is handed to macOS as a countdown, which can be measured in seconds. Longer ones use a calendar time. A calendar time is not reliable to the second, which is why the split exists.
- **Permission is asked when the panel opens**, not when you press Set, so a 10-second reminder is not lost while you answer the permission dialog.
- The fixed choices (`ReminderPresets`) and their tests were removed. The arithmetic (adding, describing, limits) moved into one small tested piece, `ReminderTiming`.

## How it is checked
Unit tests cover: hours, minutes and seconds adding up, odd values (90 minutes, 125 seconds), negative and huge values, the shortest and longest allowed times, the wording ("1 hr 5 min"), and the quick buttons carrying into minutes and hours. By hand in the installed app: set 10 seconds and watch it ring, then try 2 minutes and an exact time.

## Limits
- At least 3 seconds ahead, at most 30 days.
- The "At" mode has no seconds field; use "In" for exact seconds.
- Still no repeating reminders.

## What was learned
A feature can pass its tests and still be too rigid to be useful. Compare it with the tool people already know (here, the Clock app), and let the user say anything the tool lets them say.
