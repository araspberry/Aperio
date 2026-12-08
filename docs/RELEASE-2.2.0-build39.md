# iOS 2.2.0 (39) — December 7, 2026

Design-review release: a new Today, reading plans that update online, the "Go to" passage picker with the book dial, Paper/Sepia/Night reading, a simpler reader and Study Center, quiz and prayer redesigns, and Google sign-in that names Aperio. Merged from PR #1 (ux-review-changes → ios-rebuild, merge commit 7bc931f3); version set to 2.2.0 in b50fd06c because 2.1.3 was already released.

## What's New

Aperio 2.2: a fresh, calmer way to read

• A new Today. Begin each day with Read, Reflect and Pray in about three minutes. Your reflections and prayers are saved to your Journal.
• Reading plans, reimagined. 15 guided plans with beautiful covers, a path you can see, and grace for missed days with "Shift my plan" or "Catch up." New plans arrive without an app update.
• Find any passage fast. Type "jn 3 16" or spin the new book dial, then tap a chapter and you're reading.
• Reading made simpler. Tap a verse to highlight, note, copy, share or study it. The tab bar tucks away while you read.
• Read your way. Paper, Sepia and Night appearances, plus easy text size in the Aa menu.
• Study, all in one place. Word studies now live inside the Study Center.
• A friendlier quiz and Prayer. One question at a time with kind feedback, a guided "Pray now," and a place to remember answered prayers.
• Smoother sign-in with Google and Apple.

## What to Test (TestFlight)

- Tap Begin today on the Today tab and go through Read, Reflect and Pray.
- Start a reading plan. Plans load from plans.aperiobible.com.
- Open the Go to picker: type a reference, and try the book dial.
- Switch to Night and Sepia from the sun button.
- Sign in with Google and with Apple on the You tab.
- Try Pray now.

## Validation

- 72 core tests pass, and the release build compiles.
- UI tests for the online plans (testRemotePlanCatalog) and sign-in entry points (testSignInEntryPoints) pass.
- The owner confirmed Google sign-in end to end, with Google's page reading "continue to Aperio" (iOS client ID 516310631185-kcga6….apps.googleusercontent.com).
- A store-like simulator launch downloaded plans.aperiobible.com/catalog.json (version 2026.12.04), and the next launch reported it unchanged.

## Distribution

- Archived from ~/Documents/Codex/2026-09-29/ok/aperio-ios (ios-rebuild, b50fd06c) to ~/Library/Developer/Xcode/Archives/2026-12-07/Aperio-2.2.0-39.xcarchive. Signed for team JYTDLQ3GAT, with the App Store profile for com.aperio.bible, the Sign in with Apple entitlement, and beta-reports-active.
- The first upload as 2.1.3 (39) was refused because the 2.1.3 train is closed. 2.2.0 (39) was uploaded to App Store Connect on December 7, 2026 and accepted.
- Apple warned that from April 2027 apps must be built with the iOS 27 SDK (Xcode 27).
- Not submitted for App Store review. The What's New and What to Test text above still has to be entered in App Store Connect.
