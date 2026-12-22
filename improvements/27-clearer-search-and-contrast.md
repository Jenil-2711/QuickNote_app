# 27. Clearer search, stronger contrast, less motion

**Kind:** Polish

## What changed
- **Search** says how many notes match when it shows only eight, scrolls when long notes do not fit, and scrolls to an archived note when you open it.
- **Contrast** was measured. Faded text, buttons, and the star and bell icons were darkened, aiming for at least 4.5 to 1 on paper. Windows keep their light paper look in Dark Mode.
- **Reduce Motion** now also covers the fade when ticking a note and the welcome tour.

This closes two limits listed in iteration 20.

## How it was checked
A unit test covers counting the matches. The colours were calculated, not yet looked at on a screen; that and the scrolling need checking by hand.

## What was learned
Contrast can be calculated, so it does not have to be a matter of taste.
