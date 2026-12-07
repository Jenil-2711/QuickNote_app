# 21. Build script tidy-ups

**Kind:** Packaging

## What was bothering
Building the release files worked, but it left loose ends:
- The script printed a deprecation warning for the disk-image tool, a confusing "could not sign the resource bundle" note, and nothing told you whether the files it made were good: the checks were a separate list of commands to remember.
- Installing left an extra copy of the app in `dist/`, so Spotlight showed the app twice.

## What changed
- **The script checks its own output** and stops on a problem: the disk image checksum, the zip, which processor types the program contains, and the signature. A release now starts with four ✓ lines.
- **The resource-bundle note is gone.** The app is signed once, as a whole, with the resource bundle sealed inside it; the separate signing step only produced a warning.
- **`--install` removes the extra copy** from `dist/` after installing. The `.dmg` and `.zip` still hold the app.
- **`--arm64-only`** builds for Apple Silicon only, ready for the day the newest macOS SDK stops supporting Intel.
- **`RELEASING.md`** was updated to match: build with `--install`, read the four ✓ lines, publish the files that were checked.

## A decision: `hdiutil` stays, for now
The roadmap said to replace the deprecated `hdiutil` with `diskutil`. The replacement is new, and it has not been verified that the disk images it makes open on older macOS versions, which this app still supports (macOS 13 and later). `hdiutil`'s format opens everywhere. So it stays, with its deprecation notice hidden and a check that the file really exists, and this is to be revisited when older macOS versions are dropped.

## How it is checked
By building: the script runs on a Mac, prints the four checks, and `--install` leaves one copy of the app in `/Applications` and none in `dist/`.

## What was learned
A tool that checks its own work saves a list of manual steps. And "deprecated" is a reason to plan a replacement, not to swap it blindly before the replacement is proven.
