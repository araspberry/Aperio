# Inline word study — alignment audit · November 8, 2026

This document records the data boundary and core helper for the local iOS preview. It does not certify UI behavior, an App Store build, or a newly reviewed translation.

## Source and meaning

The bundled `data/study/<book>/<chapter>.json` files originate from the publisher's BSB text and interlinear tables, as recorded in `data/data-info.json`. The preparation script is the sibling Site's `prepare_data.py`; its inputs are `work/bsb.txt` and `work/bsb_tables.tsv`. It cleans the publisher's English phrase field, finds each phrase in order in the matching BSB verse, and saves start/end offsets only when the phrase matches. The source record points to https://berean.bible/downloads.htm, retrieved September 29, 2026.

Hebrew/Aramaic and Greek definitions come from the already-bundled Open Scriptures Strong's dictionaries: https://github.com/openscriptures/strongs. The Site retains the supplied dictionary copyright/provenance notices. No new dictionary or translation was downloaded for this change.

These are phrase alignments, not an assertion that each English word represents exactly one Hebrew or Greek word. For example, Psalm 23:1's **“is my shepherd”** shares its supplied H7462 alignment. The popup must show the selected English phrase and its supplied original form, language, transliteration, grammar, and Strong's IDs. Historical dictionary definitions describe a word's range of uses; they must not be presented as a newly researched contextual interpretation of every occurrence.

## Corpus audit

Read and checked the installed source data across **66 books, 1,189 chapters, 31,102 verse records**:

- 384,522 supplied English phrase records.
- 380,416 phrase records have at least one Strong's ID; 4,106 records have no Strong's ID and should remain unlinked.
- 31,085 verses have at least one Strong's-linked phrase. Seventeen verse records have no phrase data.
- Zero missing offsets, invalid bounds, exact-text mismatches, or overlapping ranges among the supplied records.
- Every referenced Strong's ID exists in its bundled Hebrew or Greek dictionary.
- Languages: 265,434 Hebrew phrase records, 4,200 Aramaic, and 114,888 Greek. Aramaic uses the Hebrew dictionary.
- The historical preparation manifest records **56,600 unmatched table phrases**. The UI must preserve unaligned text and must not claim complete word-by-word coverage.

The seventeen empty verse records are Nehemiah 7:68; Matthew 17:21, 18:11, 23:14; Mark 7:16, 9:44, 9:46, 11:26, 15:28; Luke 17:36, 23:17; John 5:4; Acts 8:37, 15:34, 24:7, 28:29; Romans 16:24. No mapping is fabricated for these records.

## Safe client API

`WordStudyAlignment.spans(in:words:translation:)` returns `[WordStudySpan]`. Each span contains the source record's array index as `id`, its unchanged `StudyWord`, the matching phrase as `text`, and an `NSRange` suitable for UIKit attributed text. `span(atUTF16:in:)` resolves an exact TextKit character hit; unaligned hits return nil.

Saved offsets are **Python Unicode-code-point indices, end exclusive**. They are not Swift character counts or UIKit UTF-16 indices. The helper converts scalar offsets to UTF-16 after confirming exact text equality and composed-character boundaries. It rejects missing, negative, empty, or out-of-bounds ranges; empty Strong's ID sets; stale text; and all records involved in an overlap. It never searches for a nearby matching word or guesses a replacement offset.

**NLT is intentionally unlinked.** The current Tyndale chapter responses have verse text and notes but no equivalent publisher-approved word alignment. BSB offsets and meanings cannot be attached to NLT words. NLT may still open a clearly labeled BSB language-study view, but must not imply its English words are aligned. Other future translations need their own checked mapping.

## Verification

Focused core checks in `WordStudyAlignmentTests.swift` cover the real Romans 1:24 G818 phrase, Psalm 23:1 multiword H7462 phrase, non-BMP Unicode and combining marks, missing/stale offsets without guessing, NLT suppression, conflicting overlaps, and all bundled BSB links and dictionary IDs.

Executed `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter WordStudyAlignmentTests` on November 8, 2026: **6 XCTest tests passed, 0 failures, 7.979 seconds**. The corpus-wide test itself passed in 7.874 seconds. Initial constrained invocations failed before tests because compiler-cache and nested build permissions were unavailable; those are not counted as test runs. The final command used the approved normal Xcode build access. No broader UI or full app release validation was performed by this core-data subtask.

Only local preview work is authorized; no archive, distribution package, upload, or deployment is performed by this change.
