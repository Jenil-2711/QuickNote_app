# Releasing

How a new version is made, so every release follows the same checked steps.

## 1. Prepare
1. Make sure `main` is up to date and `git status` is clean.
2. Choose the new version number (for example `1.1.0`) and write it into the `VERSION` file.
3. In `CHANGELOG.md`, rename the `[Unreleased]` section to the new version with today's date, and add a fresh empty `[Unreleased]` section above it.
4. Add an entry to `docs/progress/` if the release brings a notable change, and tick the roadmap.

## 2. Build and check
```bash
swift test
./scripts/build_app.sh --install
```
The script builds the app, the `.dmg` and the `.zip`, **checks them for you** and installs the app. Look for these lines:
```
✓ disk image checksum valid
✓ zip is intact
✓ built for: x86_64 arm64
✓ no folder names of this Mac inside
✓ signature valid
```
If any line shows ✗ the script stops: do not publish. Then try the installed app: the shortcuts, the board, the Archive, search, Open at login.

Run the CI workflow by hand once as well (**Actions → CI → Run workflow**): it holds two tests of the energy the app uses, which are skipped on your own Mac.

Optional extra check of the installed app:
```bash
codesign --verify --strict --verbose=2 "/Applications/Cozy Quick-Note Desk.app"
```

## 3. Publish
1. Commit and push: `git add -A`, `git commit -m "Release <version>"`, `git push`.
2. On GitHub: **Releases → Draft a new release**, choose a new tag `v<version>`, title `Cozy Quick-Note Desk <version>`, paste the changelog section as the description.
3. Attach the `.dmg` and the `.zip` from `dist/`, and publish.
4. Open the release page, download the `.dmg`, and check that the app and the Applications shortcut appear.

## Rules
- Publish only the files that were built and checked on a real Mac.
- The release workflow (`.github/workflows/release.yml`) runs only by hand. Do not let it replace checked files with unchecked ones.
- Never reuse or move a published tag; make a new version instead.
