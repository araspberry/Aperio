# Study Center navigation preview · November 11, 2026

Local iOS preview only; no archive, version bump, upload, public deployment or Android release.

- Verses is the initial tool; selected-verse scrolling remains intact.
- Four equal-width icons with persistent labels: Verses, Overview, Words, More.
- Compact single-row Study Center/passage header.
- Overview has a native perspective menu for Devotional, Scholarly and Prophetic.
- More provides Cross references and Timeline; both have a return control.
- Floating global + menu is hidden while Study Center is open and returns on close so it cannot cover study content.
- Existing resize handle, scroll region, graphite/sage palette, reduced-motion preference and accessibility labels remain.
- Existing UI-test references updated for renamed tools and perspective selector.

Validation: Debug simulator build passed; install and launch passed (PID 71622). Reader opened at Joshua 14. Further manual panel clicks were blocked by the computer-use service returning noWindowsAvailable despite screenshots remaining available. Do not claim a complete visual or UI-suite pass. Commentary data was not modified in this change.

## Themed perspective selector follow-up

Replaced the system Menu/Picker popup with an inline expandable graphite panel, olive borders/selection, serif titles and short descriptions. It remains inside the scrollable study content and respects reduced motion. The three original perspectives are preserved pending the owner's decision on consolidation; no commentary rewritten. Debug build passed. Full UI-suite not run.

## Single Overview approved

Owner approved one overview with no Devotional title. Removed the selector and its state, using the existing devotional content as the single Overview. Scholarly and prophetic source content remains intact for future weaving. Removed obsolete perspective instructions from fallback verse notes, and updated the existing reachability test to target the overview heading. Debug simulator build passed; no release changes.

## Insight naming

Renamed the chapter Overview tab to Insight with the lightbulb symbol, including its fallback navigation and UI-test selector. Content unchanged. Local Debug build passed; no release.

## Final tool labels

Owner approved Commentary · Insight · Lexicon · More. Renamed Verses and Words throughout tab selection, selected-verse scroll guard, Original words destination, back labels and existing UI-test references. Commentary remains the default. Inner headings are Verse-by-verse commentary, Chapter insight (above the original chapter title), and The words behind the Word. Saved commentary unchanged. Debug simulator build passed; local preview only.
