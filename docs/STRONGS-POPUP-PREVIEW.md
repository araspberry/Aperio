# Strong’s popup refinement — November 10, 2026

Owner requested a crisper popup with a little color, and fuller definitions where available. The other app’s attachment is a definition-depth reference only.

## Current presentation — owner-selected palette

The owner chose background `#FAFAFA` and `frame: none` in the interactive appearance preview, then refined the accent to Aperio's existing theme olive (`Theme.olive`, `#536143`). The word popup uses that opaque near-white surface continuously from header through the bottom safe area. The outer border, shadow, inset definition card and context box are removed. The handle, headings, original word and links share the theme olive; the Strong’s badge has a subtle 12% olive tint. Body text is `#282D2B`. Resizing, independent content scrolling, exact word alignment and saved definitions are unchanged. The earlier custom soft green (`#7BAD7F`) is superseded.

This palette applies only to the word popup; the rest of the reader and Study Center keep their established styling. No new dictionary or commentary content is part of this color change.

## Verification — theme-olive refinement

The olive-only refinement built successfully and the focused `testExpandedWordStudyPreview` passed with zero failures in 38.082 seconds. The exported city-popup screenshot confirms the olive accents on the frameless near-white surface. Results: `/tmp/aperio-strongs-olive.xcresult`; screenshots: `artifacts/strongs-preview/olive/`. The app was installed and reopened in the local simulator, retaining version 2.0.2 (33). No archive or release occurred. Direct manual simulator clicks were unavailable, so the existing UI check supplied the popup inspection and screenshots instead.

## Earlier verification — selected soft-green/white preview

Both existing focused UI checks passed on iPhone 17 Pro (iOS 26.3): `testExpandedWordStudyPreview` and `testInlineWordStudyPreview`, 2 tests / 0 failures in 63.714 seconds. These cover half-height scrolling, resizing, definition expansion, example navigation, Greek/Hebrew lookup, dismissal and opaque bottom coverage. The bottom-color assertion now accepts the expected surface per drawer, keeping the graphite assertion for the separate Study Center. Results are `/tmp/aperio-strongs-soft-green.xcresult`; screenshots and the exact source-hash record are under `artifacts/strongs-preview/soft-green/`.

The app was reopened and the new word popup visually inspected in the simulator. Version remains 2.0.2 (33). No content-generation, packaging, distribution or public deployment occurred. The initial restricted screenshot-export attempt could not write Xcode's report cache; the normal approved export succeeded.

## Earlier presentation

The first refinement used a bottom-attached graphite drawer with mint/teal accents, a thin edge, a separated header, a larger close target, and an ivory definition card. The original Hebrew/Greek form remained distinct from the selected English phrase and dictionary lemma. Strong’s IDs used a high-contrast badge. This presentation was superseded by the owner's selected palette above.

## Content and boundaries

The supplied Strong’s dictionaries are unchanged. The content model now reads their existing derivation fields, exposing word origins for 14,179 of the 14,197 bundled entries. Historical uncertainty such as “probably” and “perhaps” is retained. Traditional KJV renderings are clearly separated from definitions and grammar.

Four saved Aperio expansions provide plain-English summaries, three meaning/usage examples each, exact-passage context notes and source links:

- G4172 — city/town: Acts 14:4, with Matthew 2:23; Matthew 8:34; Hebrews 11:10 examples.
- G4128 — multitude/crowd: Acts 14:4, with John 21:6; Acts 14:4; Acts 15:12 examples.
- G818 — dishonor: Romans 1:24, with Luke 20:11; John 8:49; Acts 5:41 examples.
- H7462 — shepherd/tend: Psalm 23:1, with Genesis 29:9; Psalm 78:72; Psalm 23:1 examples.

These are original explanations checked against the primary Thayer entries (G4172/G4128/G818), Brown–Driver–Briggs (H7462), the existing Open Scriptures Strong’s dictionary, and the actual bundled Scripture and word alignments. Modern topical essays on the reference pages were not used. Every linked example actually carries the same Strong’s ID; context-specific explanations apply only to the saved passage key. A general dictionary sense is not automatically assigned to every occurrence. No occurrence-frequency claims were added. No independent or human editorial approval is claimed for these four lexical explanations.

Entries without an expansion continue showing their actual Strong’s definition. This is not a full replacement dictionary or a claim that all entries have expanded senses. BSB phrase linking and the NLT alignment boundary remain unchanged. All content is saved offline; tapping a word makes no AI request.

The source record is `artifacts/strongs-preview/source-checks.json`; explanations are bundled in `Aperio/Content/data/word-study-details.json`.

## Earlier verification — graphite/teal preview

Seven word-alignment/core tests passed, including a complete corpus check and validation that all new usage examples/context keys correspond to the same Strong’s ID. Early UI checks exposed ambiguous chapter-wide word selectors and inherited disclosure identifiers; the test selectors were narrowed and disclosure identifiers were removed from containers so their example buttons retain unique identifiers. Controlled touch scrolling is used to avoid skipping short disclosure rows.

On the iPhone 17 Pro simulator (iOS 26.3), the final `testExpandedWordStudyPreview` passed with zero failures in 39.111 seconds. It checked the Acts 14:4 city popup, half-height scrolling, expanded usage, navigation to Matthew 2:23, the people/G4128 entry, drawer resizing, access to Sources, and opaque bottom coverage. Results: `/tmp/aperio-strongs-crisp-verified.xcresult`; log: `/tmp/aperio-strongs-ui-verified.log`.

The existing `testInlineWordStudyPreview` also passed with zero failures in 23.358 seconds in the preceding run. It checked Greek and Hebrew word lookup, dismissal, retained reader passage and bottom coverage. That run’s expanded-preview test failed because of the disclosure identifier issue corrected above; the whole preceding run is not counted as passing. Results: `/tmp/aperio-strongs-crisp-scroll.xcresult`.

The final built content matches the source expansion file exactly. The simulator app was reopened successfully after verification. Visual checks of `artifacts/strongs-preview/city-popup.png` and `artifacts/strongs-preview/expanded-meanings.png` confirmed legible text, distinct sections and clean clipping while scrolling. `git diff --check` passed.

Local preview only. App version 2.0.2 (33) remains unchanged. No archive, distribution package, store action, Android change, or public Site deployment.
