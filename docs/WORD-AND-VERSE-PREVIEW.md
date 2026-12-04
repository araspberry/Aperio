# Word lookups and close-reading preview — November 8, 2026

## Owner direction

- AEV naming/translation work is on hold.
- Use the other app's screenshots as an interaction reference, not a source of commentary prose.
- In the reader, open Hebrew/Greek and Strong's definitions by tapping a mapped English word or phrase.
- In Study Center → Verses, explain individual verses or short connected groups without repeating the same passage commentary under each verse.
- Latest correction: the word popup must meet the bottom of the display. No Scripture strip underneath it.
- Preserve the native release hold. This is a local iOS simulator preview: version 2.0.2 (33), no archive, package, upload, or public deployment. Android has not been changed by this work.

## Implemented behavior

BSB word study is on initially and can be switched off at the chapter heading. The continuous Scripture text uses exact, validated phrase links. A word may belong to a phrase rather than have a one-to-one Hebrew/Greek equivalent. Missing links stay plain; no guessed word mapping is generated. See `WORD-ALIGNMENT.md` for the complete corpus audit.

A word opens a full-width, bottom-attached graphite drawer. It has a close control, adjustable handle, independent dictionary scrolling, original word form, transliteration, Strong's IDs, dictionary lemma and definition, grammar, traditional renderings, and related passage links. The home-indicator area stays opaque. The backdrop blocks underlying interactions and accessibility while the drawer is open. Verse numbers continue to open highlights/notes when Study Center is closed and select the study passage when it is open.

Dedicated, original close-reading notes now cover Romans 1 (22 sections, all 32 verses) and 1 Corinthians 14 (26 sections, all 40 verses). The original three-perspective Commentary content remains separate. Other existing verse-range sections are displayed once as passage commentary. Chapters with only an overview do not pretend to have new verse-by-verse notes; the overview remains available in Commentary. This is not complete new verse-level commentary for the whole Bible.

NLT Scripture is preserved in the Verses tab. Combined verse rows join adjacent note units when necessary so neither Scripture nor notes repeat. The popup links remain BSB-only. Tyndale's documented text API does not include NLT word alignment; Tyndale's published Word Study System is selective, not exhaustive. NLT-specific authorized digital mappings and coverage would need confirmation before enabling NLT word links. No inquiry was sent to Tyndale.

References: https://api.nlt.to/Documentation ; https://sites.tyndale.com/tyndalebibles/new-living-translation-word-study-system/

## Editorial checks

Exact files and checks are in `verse-study-review-2026-11-08/editorial-checks.json` and `independent-review.json`. Independent AI review covered all 48 sections, the five original-language glosses, full verse coverage, source support, and contested passages. The requested Romans 1:4 qualification was applied and rechecked before integration. Both drafts remain `editorial-draft`, with human theological review pending. No competitor prose or repository chapter essay was presented as fresh verse-level work. Reader actions only load saved content; no AI calls.

## Verification

- Full Swift core suite: 37 tests passed; after integrating exact reviewed content, all 8 VerseStudy tests passed, including the new real-content coverage check.
- Initial inline word lookup and horizontal-scroll UI checks: 2 passed. These verified Romans 1:24/G818, Psalm 23:1/H7462, direct notes, portrait/landscape reader containment, and vertical scrolling.
- That first popup used the system sheet. The owner spotted its bottom margin, and the implementation was replaced with the attached overlay. Final UI verification is recorded below when complete.

Final attached-drawer checks passed at 22:30 EST on November 8: 2 UI tests, 0 failures (`/tmp/aperio-study-final-preview.xcresult`). They verify Greek and Hebrew direct lookup, definition scrolling, bottom-edge graphite pixels, closing without losing reading position, verse annotations, selected verse navigation, once-only notes, half-height scrolling to Romans 1:32, read-passage return, and the chapter-overview fallback. The intermediate test run exposed content reaching the bottom padding and accessibility identifiers inherited by children; explicit drawer clipping/padding and grouped accessibility containers corrected those issues.

The live NLT regression test also passed (37.016 seconds) in `/tmp/aperio-attached-study-preview.xcresult`. That intermediate run’s other two tests failed before the final corrections, so it must not be reported as an all-passing run.

Final screenshots were exported to `artifacts/word-and-verse-preview/`. Greek popup and 1 Corinthians 14 notes were visually inspected: the popup is full width, the bottom strip is opaque, text is readable, the disclosure arrows have contrast, and verse-specific Scripture precedes its explanatory note. `git diff --check` passed. Existing test locators were updated for verse-number annotation buttons; unrelated full UI scenarios were not rerun.

Release hold remains in effect. No archive, mobile package, upload, public Site change, or Android change was performed.
