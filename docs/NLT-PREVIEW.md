# NLT integration checkpoint — November 8, 2026

The owner requested NLT for the iOS reader and identified Tyndale as the provider. They authorized reading their welcome email in Chrome. The key was stored only as the existing Aperio Site runtime secret `NLT_API_KEY` (environment revision 6). Never put it in this repository or a client build.

## Current state

- iOS preview adds staged BSB/NLT selection to the unified passage picker. Default and offline translation remain BSB. The preference persists separately from personal data.
- Online NLT chapters use `https://aperiobible.com/api/scripture/chapter`; no Tyndale key or NLT chapter text is persisted in the app. Only the current chapter is held in memory.
- Reader, notes editor, sharing, and Study Center Verses use selected text. NLT headings, footnotes and explicitly empty publisher verse markers are retained. Lexicon alignment, search results and saved offline excerpts are labeled BSB.
- Native release hold remains: no archive, build increment, distribution package, TestFlight or store upload. Version remains 2.0.2 (33).
- Android is unchanged by this NLT work.

## Checks actually run

- Swift core tests: 24 passed, including 4 new NLT tests for persistence without text/key storage, network failures, response identity, stale responses, and omitted markers.
- iPhone 17 Pro simulator debug build passed.
- Existing unified passage-picker UI test passed with new selector row.
- New live NLT UI test reached translation selection but failed waiting for verses because the deployed service returned 503. Do not call that test passed.
- Site backend tests: 83 passed, including 6 NLT tests.
- Publisher's public sample formatting checked for Psalm 23, Matthew 17, Acts 8, John 3, Romans 12. Direct check with the owner's key and local proxy returned 200 for Psalm 23.

## Hosted connection issue and prepared correction

Site project: appgprj_6abc6f07ab088191bff4f2cd1ea7df58 (public; preserve audience).
Checkout: ../aperio. Site skill workflow has already opened/synchronized this checkout.
Version 51 (source d428ef38c51c829919b47c2fcc610ae9985d7824) is deployed, with secret revision 6. It returns 503 on NLT reads due to Cloudflare not supporting fetch redirect mode `error`.
Production logs confirmed the exact error. Changed it to `manual` and reject non-OK responses, preserving the protection against forwarding the key to redirects. All 83 server tests and build pass again.
Prepared and pushed corrected source: caae03c1d279135f15063cae4db52f92f86a9589.
Exact matching deployment archive: /tmp/aperio-nlt-ready.tar.gz.
The owner resumed the direct Tyndale integration on November 8. The corrected artifact is now published as Site version 52, source caae03c1d279135f15063cae4db52f92f86a9589, environment revision 6. Deployment appgdep_6af07fc7251881919df8b1f9f35a5f3d succeeded; the Site remains public.

Live unauthenticated checks through aperiobible.com now return HTTP 200 for Psalm 23 (6 verses), Psalm 119 (176 verses, including its final verse), Matthew 17 (27 numbered entries, publisher's omitted marker at 21), and Acts 8 (40 numbered entries, omitted marker at 37). Copyright and footnotes are retained.

The native NLT UI test passed on iPhone 17 Pro (iOS 26.3) at 08:59 EST on November 8: 1 test, 0 failures. It verifies canceling staged translation changes, reading actual NLT Psalm 23, selected wording in the note editor and Study Center, BSB attribution in Lexicon, retaining NLT selection after restarting, and switching back to BSB. Result bundle: /tmp/aperio-nlt-live-preview.xcresult; log: /tmp/aperio-nlt-live-preview.log. Xcode reported a separate optional simulator-diagnostics collection warning after the passing test; compilation and the test itself succeeded. Previous successful core/backend/unified-picker checks remain applicable to the unchanged source.

The actual NLT reader and translation-picker screenshots were exported to `artifacts/nlt-preview/` and visually inspected. The NLT label, publisher headings, Scripture, book/chapter/verse controls, and centered Study Center pill are readable and retain the approved theme. The automated test leaves the preview switched back to BSB; select Translation → New Living Translation in the passage picker to explore NLT. No mobile archive, release package, build-number change, or upload was made.

## Latest steering

The owner explicitly paused YouVersion/Biblica exploration and requested proceeding with NLT through Tyndale. No YouVersion/Biblica license was accepted. Continue the iOS preview; the existing hold on packaging/uploading the mobile design remains. Android remains unchanged by this NLT integration.
