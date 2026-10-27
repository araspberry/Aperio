# Reader design preview — October 27, 2026

The owner requested this design in **both iPhone and Android**, using two supplied screenshots as interaction references while preserving Aperio's graphite, warm paper, olive and red-ribbon style.

**Release hold:** Do not archive, create a distribution package, increment the release build, upload, or publish this design until the owner has reviewed and approved its appearance. Local simulator/emulator debug previews are permitted for inspection.

## Interaction

- One paper-colored passage button replaces the separate graphite book/chapter controls. It displays the book, chapter, verse and BSB indicator.
- The picker opens as a sheet, with Book, Chapter and Verse controls pinned above the selection area, and a Read action below it.
- Full book names, Testament sections and book search remain available. Chapters and verses use touch-sized number grids.
- Selecting a new book stages its introduction; choosing a chapter opens the verse grid. Changing the chapter resets the verse safely. Only Read commits the destination and leaves an active thread. Closing or dismissing the sheet preserves the reader's place.
- Study Center's closed pill is centered on the full screen width, with text and an olive chevron only (the book icon and its ribbon were removed at the owner's request). It uses the reading page's exact paper color and a subtle border/shadow. Its open, opaque graphite study drawer retains its adjustable height and independent content scrolling.
- The existing header, + menu, Scripture, commentary and personal data behavior remain in place. No new Bible translation or standalone Strong's feature is included in this visual experiment.

## Verification

Passed on October 27:

- iPhone 17 Pro and iPhone 16e simulators (iOS 26.3): the unified picker UI test passes on both sizes. It checks direct Romans 1:24 navigation, cancel preserving the previous passage, reset/bounds when switching to Obadiah, and the study drawer covering the bottom edge.
- Pixel 7 / API 36 emulator: all nine instrumented checks pass, including the revised picker flow, introductions, highlights/notes, saved-data integrity, remembered-word search, floating menu, study resizing/independent scrolling and three-digit verse numbering.
- Actual native screenshots inspected for the reader, book grid and verse grid. Debug previews only. No App Store archive, release AAB/IPA, build-number increment, store upload or website deployment was made for this design.

The iOS targeted test and Android instrumented suite are the checks run for this change; this is not a new full release-acceptance run. A complete device/accessibility matrix and release validation remain for after visual approval.

Preview captures/logs are retained in each repository's ignored `artifacts/reader-preview/` folder. Android's log is `artifacts/reader-preview-test.log`. The previous Android release-bundle report belongs to the earlier source checkpoint and must not be used to certify this changed UI.

Follow-up: centered the Study Center pill on the full screen and removed its book/ribbon icon. iOS simulator build and Android Kotlin compilation passed; the refreshed iPhone preview was visually checked at Hebrews 11:8. The earlier full preview UI checks were not repeated for this layout-only adjustment. Release hold remains in effect.
