# Current commentary status · November 11, 2026

**Owner-supplied spreadsheet import supersedes the earlier writing queue below.** Saved coverage is now **66 books / 1,189 chapters / 31,102 verse slots / 30,081 explanation units**, with zero missing chapters or verse slots.

The owner instructed us to preserve spreadsheet wording and paragraph breaks and retain existing commentary. Imported 28,936 workbook entries; retained 72 chapters covering 2,150 verses unchanged; added 16 independently reviewed textual-variant notes. Book names and references matched exactly. The source workbook has 31,086 rows. The old hourly writing automation is PAUSED; do not resume it or overwrite imported content.

See `verse-study/owner-import/IMPORT-REPORT.md`, `reconciliation.json`, `verification.json`, archived `source.xlsx` and exact import records. Import records are distinct from independent AI reviews: the workbook is owner-supplied and has NOT been independently reviewed. Human theological review remains pending. Structural audit and native content tests pass. All compiled chapter hashes match. Simulator build/install/launch passed, and imported John 13:15 was visually checked.

**Release hold remains:** local preview only, no archive/version bump/store submission/public Site deployment/Android release. Scripture and existing chapter essays are unchanged. Future improvements must preserve owner text unless expressly authorized.

---

## Historical writing checkpoints (superseded by import)

# Whole-Bible close-reading commentary

## Current owner direction · November 9, 2026

The owner approved the Romans 1 / 1 Corinthians 14 Verses preview and requested: “Looks good! move forward and run the verses commentary throughout the entirety of the scripture please.”

The target is **66 books, 1,189 chapters, 31,102 canonical verses**, covered by original Aperio explanations for individual verses or small connected groups. This is a new close-reading collection, separate from the existing three-perspective chapter essays. The September 30 choice to use repository chapter essays remains in force for those essays; it must not be interpreted as complete verse-level coverage or permission to relabel whole essays as verse notes.

The native release hold remains: local content and simulator verification only. Do not archive, package, bump the version, submit to either store, publish the Site, or overwrite later edits without direction changing that hold. Android packaging remains deferred. Do not change the live website's audience.

## Actual coverage and resume point

`Aperio/Content/data/verse-study/index.json` is the generated availability manifest. `docs/verse-study/coverage.json` records each book and every missing chapter in canonical order. These files are derived from actual saved JSON plus exact-hash independent review records. They must never claim the 1,189 existing chapter essays as completed close-reading notes.

Run `python3 scripts/verse_study.py next --limit 4` from the native checkout to find the next batch. Read saved drafts and check active agents before assigning work. Initial expansion scratch directory: `../work/verse-study-expansion/`. The approved prototypes remain Romans 1 and 1 Corinthians 14.

November 10 evening checkpoint: Genesis 1–50 and Exodus 1–10 are integrated at exact independently reviewed hashes, alongside Romans 1 and 1 Corinthians 14. Coverage is **62 chapters / 1,879 verses / 1,017 units**, leaving **1,127 chapters**. Genesis remains the first complete book. The actual next queue is **Exodus 11–14**; inspect active agents and saved work first and reduce a batch for difficult passages when appropriate.

The latest streamlined four-chapter continuation, Exodus 7–10, added **121 verses, 59 units, 118 paragraphs and 6,103 words**. Every unit, all 46 source entries and both complete writer records received parent and independent readings. The reviewer requested a title clarification at 9:12 so the account’s narrated hardening is not confused with earlier explicit forecasts. That correction and the writer’s two Exodus 8 clarifications were reread before exact final sealing. All six frozen draft/evidence hashes matched. Human theological review remains pending.

Exact-byte integration, corpus audit, ten pipeline tests, eight app-content tests, Debug simulator build, all 62 compiled chapter hashes and installation/launch passed. Version **2.0.2 (33)**, all 14 protected files and all 58 earlier chapter files are unchanged. The normal simulator profile was preserved; no fresh visual inspection or full UI-suite pass is claimed. Details: `verse-study/verification-2026-11-10-exodus7-10.json` and `verse-study/review-evidence/exodus7-10`.

The measurement through simulator launch and the following usage snapshot was **15 minutes 49 seconds**, with the shared weekly meter **89% → 95% (+6 percentage points; 5% remaining at snapshot)**. The earlier Exodus 3–6 pilot took 9 minutes 18 seconds with +10 points and 106 verses; its full record remains in `verse-study/verification-2026-11-10-exodus3-6.json`. These are observations from a shared, rounded and potentially delayed account meter, not exact task-credit attribution, a guaranteed savings rate or a forecast for finishing the Bible. Final administrative recording followed measurement. No scheduler settings changed this run.

The notes retain both divine and human hardening; leave uncertain insect identities and the livestock scope qualified; trace God’s covenant love, His warning that lets Egyptians shelter lives, the later finger-of-God/Spirit connection through Luke 11 and Matthew 12, and creation/light themes without forcing them. Every source supports the actual claim. Preserve the owner’s later olive #536143, frameless #FAFAFA Strong’s popup. All earlier evidence remains intact; older Genesis 6 and 9 chapter-essay issues remain separate follow-ups. All four current drafts are integrated; no unfinished drafts remain in this batch.

The owner renewed the request to complete all remaining chapters on November 9. Automatic continuation has now been enabled and verified through the existing `continue-aperio-commentary` heartbeat, renamed “Continue Aperio verse commentary,” running hourly in this same chat. Its new prompt is scoped to this dedicated close-reading collection and preserves the mobile/public release hold; it does not restart the old chapter-essay rewrite. Check the actual scheduler state before claiming it is still active. Each run must check active agents, saved drafts, exact review records, and the missing-chapter queue to avoid duplicate work. Pause the continuation when every chapter has complete saved verse notes with recorded checks and passing validation, or when the user asks to pause or stop. Completion of AI-reviewed drafts remains separate from human theological approval and release.

## Editorial standard

- **Owner voice refinement · November 10:** Write with the depth of a scholar who knows Scripture and can make commentary relatable, illuminating, and relevant. Connect biblical passages in context and draw out God’s love and power, redemptive foreshadowing, and the Holy Spirit’s power and presence where the text or a well-supported canonical connection warrants it. Explain why these connections matter for lived faith. Distinguish explicit statements, later canonical connections, typological/theological readings, and application; do not manufacture foreshadowing, equate every divine-presence reference with an explicit mention of the Spirit, or present a devotional insight as a newly revealed fact. Preserve natural prose and passage-specific depth instead of adding these themes as a repeated template.
- **Scripture interpreting Scripture — owner direction, November 9:** When an interpretation is disputed, trace the phrase or idea through other biblical passages and explain how those connections illuminate the passage. Begin with its immediate argument, then weigh close original-language parallels and wider canonical themes. Distinguish the same Hebrew/Greek wording from a similar English rendering, and account for each passage's context, genre, and purpose. Consider relevant counterevidence as well as support; shared vocabulary alone does not make two referents identical. Explain which reading has the strongest case when the evidence warrants a preference, rather than merely listing alternatives as equally supported. Retain uncertainty where the evidence does not settle the question, and distinguish an explicit statement from a likely connection, later theological interpretation, or application.
- **Genesis 6 example / AEV editorial voice:** The owner favors the heavenly/angelic understanding of the sons of God and asks for its biblical evidence to be explained. Job 1:6 and 2:1 supply matching Hebrew wording; Job 38:7 supplies closely related wording in a creation setting. Jude 6–7 and 2 Peter 2:4–5 are relevant later canonical connections, with the connection identified as interpretive. Give this reading a reasoned preference while acknowledging the passage's limits. Do not make reported giant stature proof of supernatural parentage or invent reproductive mechanics. The owner described this as shaping how AEV reads. This direction currently governs the commentary; it does not by itself authorize altering the supplied Bible translations or asserting that an AEV translation has been completed.
- Write a natural, accessible scholarly explanation of what each verse or short group says, how it fits the argument or narrative, and why its details matter. Usually use one to three verses per unit; use a longer coherent group only when appropriate to lists, poems, or a tightly connected thought. Do not force arbitrary divisions.
- Aim for two concise, substantive paragraphs per unit, typically 60–110 words. Difficult units may need more. Genealogies, repeated laws, and poetry still deserve specific explanation; do not fill coverage with generic applications or a repeated template.
- Name Paul, David, Moses, and other biblical people appropriately. Do not assert disputed historical authorship as established fact merely to avoid the word “speaker.”
- Original-language insights should explain a genuine detail in context. Check Hebrew/Greek against named lexical or translator sources, including the actual word form and range of meaning. Do not infer theology from etymology alone or invent a one-to-one English alignment.
- Distinguish the passage's immediate meaning, later canonical connections, Christian theological interpretation, and present-day application. Treat disputed readings and difficult ethical passages carefully without claiming scholarly consensus that the sources do not support.
- Use bundled Scripture and appropriate primary lexical/translator/scholarly sources. Record `sourceIds` for each unit and a resolvable `sources` list. Read the sources; a URL attached without checking is not evidence of review. Do not copy competitor notes, copyrighted study-Bible prose, or repository essays as fresh work.
- Notes must work beside the user's selected Scripture translation. BSB is the canonical numbering/reference base; NLT text still comes through its existing authorized API. Commentary expansion does not authorize NLT word mappings or new translation licensing.
- Retain `editorial-draft`; human theological review is pending. Independent AI review is a separate, limited check, never human theological approval.
- All commentary is saved in advance. No reading action, verse tap, translation change, or missing-content fallback may generate text or call an AI API.

## Writing, review, and integration

Use the owner-approved streamlined four-chapter approach as the normal batch, reducing it for unusually difficult passages. Give writers and the independent reviewer focused context, reuse verified source references where relevant, and keep actual per-unit evidence concise. Reduce repeated setup and administration rather than explanation depth or independent review; do not silently downgrade model settings. Source sharing is a starting point, not proof a reviewer inspected a claim. Preserve full source checks, parent reading, exact final hashes and the existing validation gate. Writers use the parent work directory and never edit the app's content bundle. A separate agent reads every unit, checks its exact verse coverage, actual language and historical claims, cross-references, sources, clarity, and relevant interpretive qualifications. The parent reviews the result and alone integrates the exact checked files.

Draft schema is illustrated by `Aperio/Content/data/verse-study/44/1.json`: `bookIndex` (zero-based), `chapter`, `title`, `status`, `sections` with `start`, `end`, `title`, `paragraphs`, `sourceIds`, and `sources` with `id`, `label`, `url`. Every verse must belong to exactly one unit, in sequence.

Independent review JSON must include reviewer identity, review date, `decision: passed-independent-ai-review-for-preview`, `humanTheologicalReview: pending`, actual checks, consulted source URLs, resolved corrections, and an empty required-corrections list. Each `drafts` entry records file, `bookIndex`, `chapter`, writer, SHA-256, unit count, expected/covered verses, missing/duplicate verses, and paragraph word count. Hashes must describe the final corrected bytes.

Integrate only after resolving required corrections:

```sh
python3 scripts/verse_study.py integrate --review /absolute/path/to/batch-independent-review.json /absolute/path/to/draft.json
python3 scripts/verse_study.py audit --write
python3 -m unittest discover -s scripts -p test_verse_study.py -v
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test --filter VerseStudyTests
```

Integration refuses unreviewed/changed files and overwrites, validates all unit source IDs and exact coverage, rejects duplicate paragraphs, preserves exact file bytes, and rebuilds the manifest and queue. Existing human edits must never be silently replaced. Existing broader passage commentary remains a fallback, displayed once; chapter essays remain in Commentary.

The native resources use a folder reference, so new data files do not require regenerating the Xcode project. Validate bundled rendering in the simulator after a meaningful content batch; data-only work does not require a store build. Record what actually ran and its result, including failures and limits. Do not repeat an unchanged full UI suite for every chapter.

## Completion and communication

Count independently reviewed close-reading chapters, units, verses, and completed books separately from drafts awaiting review, available chapter overviews, and publication. A book is complete only when all its chapters and verses are present and reviewed. A whole-Bible completion requires all 1,189 chapters, 31,102 verses, actual review evidence, and passing validation. Public/mobile publication is a separate status and remains on hold.

Preserve unfinished drafts and accurate next steps across handoffs. Never report that background work is running merely because a continuation document exists.


## November 11 resumed checkpoint
Exodus 11–12 are now integrated from the saved independent review at its exact hashes. Coverage is **64 chapters / 1,940 verses / 1,046 units**, leaving **1,125 chapters**. The corpus audit and all ten pipeline tests passed. Swift tests initially encountered local cache permissions; the retry and simulator refresh are pending. Do not claim simulator verification for this batch yet. Resume from `../work/verse-study-expansion/exodus11-12/run-state.json` and finish verification before new writing. Next missing chapters are Exodus 13–16. Human theological review and the public/mobile release hold remain in place.

November 11 verification follow-up: all eight Swift content tests and the Debug simulator build passed. All 64 compiled chapter hashes match reviewed source; 14 protected files and 62 previous chapters are unchanged. Simulator installation/launch is running; confirm its outcome before claiming refresh. Evidence is saved in `verse-study/review-evidence/exodus11-12`. No release occurred.

Simulator installation and normal-profile launch subsequently passed (process 52096). Exodus 11–12 verification is complete; no fresh visual inspection is claimed. Resume Exodus 13–16.


## November 11 Exodus 13–16 checkpoint
Integrated four independently reviewed chapters: 116 verses, 47 units, 94 paragraphs, 4,742 words. Total **68 chapters / 2,056 verses / 1,093 units**, with **1,121 chapters remaining**. All units received parent reading and independent review; all 16 source URLs were independently read. No corrections required. Corpus audit, ten pipeline tests, eight Swift tests, Debug build and all 68 compiled source/review hashes passed. Fourteen protected files and the earlier 62 baseline chapters remain unchanged. Simulator install/launch was initiated; confirm session 49481. Evidence: `verse-study/review-evidence/exodus13-16`. Next queue Exodus 17–20. Human review remains pending; no public/store release.

Exodus 13–16 simulator installation and normal-profile launch confirmed (process 54553). Batch complete for local preview; no fresh visual check claimed.


## November 11 Exodus 17–20 completion
Four chapters added: 94 verses, 36 units, 3,601 words. Total **72 chapters / 2,150 verses / 1,129 units**; **1,117 chapters remain**. All units read by parent and independently reviewed against 17 actual sources; human review pending. Audit, ten pipeline tests, eight Swift tests, Debug build and all 72 compiled hashes passed. All 68 prior chapter files unchanged. Simulator installed and launched (59603); no fresh visual check claimed. Initial review filename collision was safely refused and resolved using a distinct filename without changing review bytes. Evidence: `verse-study/review-evidence/exodus17-20`. Next Exodus 21–24. No public/store release.
