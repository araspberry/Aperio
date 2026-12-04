# iPad landscape Study Center — local preview

2026-11-24. Requested by the owner: place Study Center on the right like the desktop website when the iPad is in landscape.

## Behavior

- Wide landscape iPad windows (at least 900 points wide) show a full-height graphite Study Center beside Scripture, below the app header. The reader shrinks to make room; no left sidebar is added.
- The passage picker stays centered over the Scripture column. Closed landscape reading uses a centered column capped at 880 points.
- Drag the vertical divider to resize. The default width is 420 points, minimum 320, maximum 640, further constrained to 52% of the window and to leave at least 420 points for Scripture. Width is saved on the device. Double-tap resets it; VoiceOver adjustable actions change it in 40-point steps.
- Portrait, narrow iPad multitasking windows, and iPhones retain the bottom drawer. The same StudyCenter view survives rotation so the selected tool and verse are retained.
- Commentary, Insight, Lexicon, More, passage selection, and linked words retain their existing behavior. No audio or content changes.

## Actual validation

- Simulator build succeeded.
- `testIPadLandscapeStudySidebar` passed on iPad Pro 13-inch (M5) and iPad mini (A17 Pro), iOS 26.3. Checks include nonoverlapping Scripture/study frames, picker alignment, resizing, saved width after closing/reopening, portrait and both landscape orientations, selected Insight persistence, verse selection from Scripture, picker dismissal, full reader width after closing, and absence of audio controls.
- Existing `testVerseByVersePreview` passed on iPhone 16e, iOS 26.3: full/half drawer expansion, independent study scrolling, bottom coverage, read-passage navigation, and notes across passages.
- Live simulator visually inspected with Psalm 23 open: full landscape display, right sidebar and readable parallel columns. The initial XCTest screenshot export was cropped by the simulator capture; live visual inspection and a subsequent simctl screenshot verified the actual full display.
- Test results and logs: `work/ipad-landscape/{ipad-13,ipad-mini,iphone}.xcresult` and corresponding logs. Preview: `work/ipad-landscape/ipad-landscape-preview.png`.
- Narrow multitasking fallback is implemented but was not manually exercised in Split View. VoiceOver resize actions were implemented but not tested with VoiceOver enabled.

## Scope and release

Only ReaderView.swift, StudyCenter.swift, the focused UI test, and this note were changed for this request. Preexisting repository work was preserved; before-copies of those Swift files are in `work/ipad-landscape/`. Version remains 2.1.1 (36). No archive, upload, App Store submission, or website deployment was performed. The 13-inch iPad simulator is left open in landscape with Study Center visible.

## Final source hashes

- `Aperio/Views/ReaderView.swift`: `49aa7e3f18c71487e99fde65cc029acd613eb8672cec0a4e49c29622282852fe`
- `Aperio/Views/StudyCenter.swift`: `3b7e3c725e9bf5e56d005b0cd4d3b481eee1d103e4d6a96d1c16b4ccddd6e2e5`
- `AperioUITests/AperioUITests.swift`: `dc81899377b3d4d9ead99e1a215f5d9a04dbb3fcf2aff25cf824621cc76942e4`
