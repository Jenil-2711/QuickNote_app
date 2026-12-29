# Privacy

Cozy Quick-Note Desk is a free project of one person. It has no server with your notes, no advertising and no statistics.

## Without an account
Everything stays on your Mac: notes, pictures and settings. The app does not use the internet at all.

## With an account
You can sign up with Google, to have the same notes on all your Macs.

**What the app gets from Google:** your email address, your name, and one hidden folder in your Google Drive that only this app can open. It cannot see anything else in your Drive.

**What is kept there:** your notes, boards and rooms, the pictures on your notes, how your rooms look, and the name you chose. If you use encryption, all of it except that name is encrypted there, too, and only your recovery key opens it on a new Mac.

**What the maker of the app can see:** nothing. Your notes go from your Mac straight to your own Google Drive.

**The code for a new email:** when you sign up, a small server sends a code to your address. It asks Google whether the address is yours, sends the code, and forgets both. So that nobody can ask without end, it remembers for up to an hour that a Google account has asked; this is never written down. It keeps no list of users. The mail is sent with Gmail, and the server runs at Vercel; both may keep technical records of their own for a while, as every mail and web service does.

**On your Mac:** the key for your folder is in the Keychain. The app never sees your Google password.

The app uses what it gets from Google only for what is described here. This follows the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), including the Limited Use requirements.

## Leaving
- **Log out:** your notes leave the board on this Mac and stay in your Drive. A copy stays in the backups on this Mac.
- **Delete my account** (Settings > Account): everything the app kept in your Drive is deleted. The notes on your Mac stay.
- You can also take the permission away in your [Google account](https://myaccount.google.com/connections).

## Questions
Open an [issue](https://github.com/Jenil-2711/QuickNote_app/issues). Please do not write anything private there.
