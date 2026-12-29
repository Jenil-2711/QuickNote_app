# 74. A login, and the same notes on every Mac

**Kind:** Feature

## Goal
Sign in on a new Mac, and everything is there. Without an account, the app works as it always did.

## How it works
- **Sign up** with Google, type the code from the email, choose a name. Later a login needs no code. An email without an account is told so.
- Notes, boards, rooms, pictures on notes and the look of each room are kept in a hidden folder of **your own** Google Drive.
- Changes go out a few seconds after you pause. What other Macs wrote is looked for when you come to the app, and every few minutes while you are in it.
- **Log out** saves everything first; without a connection you stay logged in. **Delete my account** removes everything online and nothing on the Mac.
- With encryption, everything online is encrypted as well. A new Mac asks once for the recovery key.

## The page
A whole window with a view: a kitten looks out at the city, a leaf glows, and thoughts fly up from it as notes. It is morning, evening or night, as it is outside. The leaf floats and a few sparks rise; nothing moves with "Reduce Motion", in Low Power Mode or behind another app. `scripts/generate_login.py` paints it. The first version was a small paper card and looked like a form.

## Never losing a note
- Each Mac writes only its own file and reads the others, so none can overwrite another.
- The parts of a note (words, picture, state, place) are merged separately. If two Macs changed the same words, both versions stay, as two notes.
- Writing is stronger than deleting. Notes that are only missing are never taken for deleted ones: a Mac that cannot read its file cannot empty the others.
- New notes are saved on the Mac before it remembers that it knows them. The first time, a backup is made. While you write, nothing is put into your notes.

## The code
`server/` sends it and forgets it. The app keeps a sealed ticket that only the server can check, so no list of users is needed. It sends only to the address that Google confirms.

## How it was checked
Three imaginary Macs do anything at any time and read old files of each other, thousands of times, and no words may be missing. This found a real mistake: the parts of a note counted their changes separately, so that a deletion could seem to know words it had never seen. Real notes files are synced between imaginary Macs, with encryption, without internet, after a backup and after a lost memory.
