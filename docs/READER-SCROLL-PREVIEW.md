# Reader horizontal movement fix — 2026-11-08

Status: native iOS simulator preview only. Version/build remains 2.0.2 (33). No archive, package, TestFlight upload, or App Store submission. The installed release on the user's phone does not receive this fix until a later app update.

## Report and change

The user's installed-app screenshots show 1 Corinthians 14 with Scripture displaced to the left/right while the header stays stationary. That release still uses the old two-button passage picker; the pending preview retains the already-approved unified picker and centered, icon-free Study Center pill.

- Constrain Scripture content to the available reader width, including after rotation.
- Explicit vertical scroll axis, horizontal bounce disabled on the Scripture scroll view only; vertical scrolling remains enabled. Study Center and picker scroll views are unaffected.
- Use a tap recognizer and accessible button action for verse selection. During verification, the original SwiftUI Button treated a horizontal swipe as a note-opening tap when horizontal movement was disabled; the tap recognizer fixes that side effect while preserving notes, highlights, and context menus.

## Actual verification

Debug simulator build succeeded. `testReaderStaysWithinScreenWhileScrolling()` executed on iPhone 17 Pro, iOS 26.3, and passed (1 test, 0 failures, 41.460 seconds).

Checked 1 Corinthians 14:3 horizontal swipes in both directions, no accidental note editor, diagonal vertical scrolling, Psalm 119:100 width, portrait/landscape rotation, Study Center resizing and Lexicon access, and direct verse tap opening the note editor. The Psalm 119 screenshot was exported and visually inspected. Font size beyond the default and physical-device behavior were not tested in this run.

Evidence:
- `/tmp/aperio-reader-horizontal-tap.xcresult`
- `/tmp/aperio-reader-horizontal-tap.log`
- `artifacts/reader-horizontal-lock/4F31A43B-60FE-42A1-B6EC-DA7446664256.png`

The first test invocation without parentheses selected zero tests, so it was not counted as verification. The next run exposed the swipe-to-notes issue; only the final passing run listed above validates the final source.

Existing NLT and quiz preview work is preserved. No website or Android changes in this fix.
