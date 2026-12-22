# 28. Automatic tests that run again, and smaller screenshots

**Kind:** Engineering quality

## What happened
Every recent automatic test run on GitHub had been cancelled before it began, so nothing had been checked.

## Cause and fix
- **Tests:** the workflow asked for `macos-14`, which GitHub no longer offers. It now uses `macos-15`, and so does the release workflow.
- **Release workflow:** its instructions said that pushing a tag starts it. It runs only by hand, and now says so.
- **Screenshots:** seven pictures took about 45 MB. They are now at most 1600 pixels wide and take 1.7 MB together. The old ones stay in the git history.

## How it was checked
The unchanged code was built and tested first on `macos-15`, then the new code: 75 tests pass. The release workflow has not been run.

## What was learned
A check that never runs looks a lot like a check that passes.
