# 22. Reminders

**Kind:** Feature

## Goal
A note about something that has a time ("call the bank at 3") should be able to tap you on the shoulder, even when the app's window is closed.

## How it works
- Every note has a **bell** button. It opens a small panel with one-click choices (in 1 hour, this evening, tomorrow 9 am, next Monday 9 am), a date and time picker, and a Remove button.
- At the chosen time macOS shows a normal **notification** with the note's text. Clicking it opens the room at that note, with the glowing outline.
- A note with a reminder shows a filled bell. Finishing or deleting the note cancels its reminder. Editing the text refreshes the notification so it never shows old words.
- When the app starts, it forgets reminders whose time has passed and re-checks that the notifications scheduled with macOS match the notes.

## Design choices
- **macOS delivers the notification, not the app.** The app hands over the reminder to the system, which keeps it and shows it on time, even if the app is in the background. So there is no timer or background work in the app for this.
- One small sleeping task in the app wakes at the next reminder time to switch the bell off, so a lit bell never points at a time that has gone by. It costs nothing while it waits.
- The notification service sits behind a small interface, so the tests use a stand-in and never touch the real notification system.
- Older notes files simply have no reminder field and load as before.

## Limits
- Reminders need the installed app. Notifications do not work with `swift run`, and the picker says so.
- macOS asks for permission the first time. If it was refused, the picker explains how to switch notifications on in System Settings.
- No repeating reminders, and no sync between devices.
- Focus modes can silence notifications, as for any app.

## How it is checked
Unit tests cover: setting a reminder, ignoring a time in the past, clearing it, finishing and deleting a note cancelling it, editing text refreshing the notification, start-up forgetting past reminders, old files loading, and the one-click choices on a fixed date. The notification itself is checked by hand in the installed app: set a reminder a minute ahead and wait.

## What was learned
Hand a job to the system whenever the system already does it well. The app stays idle, and the reminder still arrives when the app is not running in front.
