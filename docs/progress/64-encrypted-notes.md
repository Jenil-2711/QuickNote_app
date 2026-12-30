# 64. Encrypted notes

**Kind:** Feature

## Goal
A copy of your notes file is worthless to anybody else, and you never have to type a password.

## How it works
- Switch it on in **Settings > Notes and boards > Encryption**. The app makes a recovery key by chance, only for you: 28 letters and digits in seven parts. You save it, type two of its parts, and encryption begins.
- The everyday key is in the Keychain of the Mac. The app uses it by itself.
- On a new Mac, or if the Keychain is lost, the room asks for the recovery key once.
- You can look at the recovery key again, make a new one, or switch encryption off. Each needs Touch ID or the password of the Mac.

## What is encrypted
The notes with Archive and Trash, all backups and older copies, pictures on notes, your own templates, and the unfinished words on the leaf. Reminders no longer give the words of a note to macOS. Photos in the frames and music are not encrypted.

## How a file looks
A name (`COZYSAFE1`), a random salt, the everyday key encrypted with the recovery key, and then the contents, encrypted with the everyday key. Everything uses AES-256-GCM from Apple's CryptoKit, which also notices any change; the recovery key (130 random bits) goes through HKDF-SHA256. So a single old backup can be opened with the recovery key alone.

## Never losing a note
1. Every new file is written into a separate folder, brought to the disk, opened again and compared with the original.
2. Only when all of them match does the key go into the Keychain, and it is read back from there.
3. Only then does each file take the place of its original, in one step.

After a power cut some files are encrypted and some are not. Both can be read, and the next start finishes the work. While changing to a new key, the Keychain holds both keys until the last file is done. Without the key the app writes nothing at all over encrypted notes.

## What it does not do
- If the recovery key and the Mac are both lost, nobody can open the notes.
- It does not protect against someone who knows the password of your Mac.
- Copies made earlier by Time Machine or others stay readable.

## Signing your own copy
macOS recognises an app by its signature. `build_app.sh --install` signs the copy in Applications with your own free Apple Development certificate, if there is one, so that the Keychain does not ask for your password after each update. The disk image and the zip stay without it, because a certificate contains the name of its owner.

## A mistake on the way
Two tests drew the page with Settings, and that page opens the notes of the app: the real ones of whoever runs the tests. Nothing was written, but with encryption on, the test program asked the Keychain for the real key, and a later test failed because its notes were encrypted too. While tests run, the app now has an empty folder and no Keychain (`TestRun`), and a test makes sure of it.

## How it was checked
Thirteen tests are only about losing nothing: interruptions, a Keychain that refuses or forgets, wrong and missing keys, damaged files, backups, dates, and switching everything off again. The clean-up of unused pictures looks for their names in the notes; it now opens encrypted files for that and deletes nothing if one stays closed.
