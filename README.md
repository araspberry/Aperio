# Aperio for iOS

## Submitted iOS release — 2.1.3 (38)

Build 38 was uploaded and submitted to Apple on November 25, 2026. The last observed status was Waiting for Review; this repository does not report live App Store status. See [the release record](docs/RELEASE-2.1.3-build38.md) and [backup and restore instructions](docs/BUILD38-BACKUP.md). The `ios-v2.1.3-build38` tag preserves the submitted source. Android and the hosted website/backend are separate projects.

A fresh SwiftUI implementation of the Aperio reading experience. This branch contains only the new native app, its tests and build tooling, and the current website's saved content and artwork. The earlier Expo app is a reference, not a dependency.

## Run

Open `Aperio.xcodeproj`, choose the Aperio scheme and an iPhone simulator, then Run. Requires Xcode 26.2; deployment target iOS 17.0. iPhone and iPad layouts are supported.

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Aperio.xcodeproj -scheme Aperio -sdk iphonesimulator -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

The checked-in project has no third-party runtime packages. `scripts/create_project.py` regenerates the project after adding Swift files. The app icon reuses the owner's original leather-book/flame-A design with graphite and olive colors and its red ribbon. The edited master and provenance are in `design/`; `scripts/render-icon.swift` packages it as an opaque 1024-pixel sRGB icon.

## Included

- Floating + navigation for Home, Bible, Prayer, Saved and Account, available while studying; a separate floating Study Center pill on the Bible screen.
- Offline BSB text for 66 books / 1,189 chapters, 66 introductions, saved three-perspective commentary, Hebrew/Greek phrase study, lexicons, available passage cross-references and chapter timeline context.
- Current graphite/pearl/olive visual direction, all nine motion covers, daily Scripture, quizzes, themed reading threads with persistent progress and continuation controls.
- Direct verse-tap highlights, notes and bookmarks, without opening Study Center; prayer creation/editing/answered status; text-size preferences; Scripture search; backup export and merge restore.
- Read-only migration of the previous app's local SQLite notes, highlights, bookmarks, prayers and reading position. The original database remains untouched.

## Accounts and storage

Apple and Google sign-in are optional. Signed-in notes, highlights, and bookmarks sync with the Aperio website; offline edits sync on reconnection. Guest data remains separate and can be imported explicitly. Prayers, reading progress, quiz results, and settings remain on-device. Existing legacy database files are never deleted. Audio narration is deferred and excluded from build 38.

## Historical release notes

The notes below document earlier builds and their status at the time. For build 38, use the release record linked above.

Version 2.0.1 adds the user-approved US App Store giving route, opening the existing Stripe website in an external browser after a current StoreKit storefront check. Non-US or unavailable storefronts do not show Give; no app benefits are sold or unlocked. Optional Verse of the Day signup saves email, optional name and explicit consent in the hosted database. Daily email delivery is still being prepared; the screen says so. Personal reading data remains on this device.

## Current update — 2.0.1 (31)

Optional daily verse phone notifications now sit beside the independent email signup. Readers choose a time and sound, preview the alert, and tap to open its exact verse. These are local iOS notifications with a rolling 60-day schedule refreshed when the app opens, not server push. See `docs/DAILY-NOTIFICATIONS-30.md` for behavior, checks, and release status.

Email availability and preparation wording refresh from the existing server configuration when the email screen opens. Enabling the email provider later can change that state without another native update. Sending and confirmation remain backend work.

Ranked offline search finds remembered wording, selected related words, typos, references and common passage phrases. Both “Works tested in fire” and “Works tested by fire” rank 1 Corinthians 3:13 first. Chapter selection is independent of the book picker. Study Center opens halfway up the screen, drags continuously, and remains opaque to the bottom. The smaller wordmark has a subtle Bible App subtitle; the envelope opens signup, while Settings remains in the scrollable + menu.

Apple’s public lookup on October 12 confirms 2.0.0 released October 7. The older notes below describe the prior submission stage. See `docs/MOBILE-UPDATE-28.md` for current validation, limitations and delivery status.

App Store record: Aperio Bible, Apple ID `6763618868`, bundle identifier `com.aperio.bible`, Apple team `JYTDLQ3GAT`. Both identity values were confirmed in App Store Connect / the existing development certificate on October 6, 2026. The current released version is 1.1.0; 1.2.0 build 24 was rejected. This rebuild first reached TestFlight as 2.0.0 build 25 on October 6, 2026. Build 26 with the bottom-covering Study Center has also processed. Build 27 adds the recolored original app icon, uploaded successfully at 11:30 EDT, and completed Apple processing. Build 27 is selected for the 2.0.0 draft App Store version. Listing text, subtitle, replacement URLs, and four current screenshots per iPhone/iPad were saved on October 6. The owner approved removal of the legacy listing screenshots. Content Rights is corrected, and the published privacy label is retained for the currently released 1.1.0 per Apple guidance; update it when 2.0 is released. Update Review succeeded and build 27 is Ready for Review. Final Resubmit to App Review has not been clicked.

See `docs/IOS-REBUILD.md` for reference and release notes. Content attribution is included under `Aperio/Content/`.

## Verified preview

The native iPhone simulator build launches, the signed device archive builds, all five core/data tests pass, and the native UI regression passes (Study Center, Lexicon return, floating navigation and Study Center pill, direct verse note/highlight, prayer, restart persistence and Genesis introduction). The user refreshed Xcode sign-in and accepted Apple's updated Developer Agreement; App Store export then succeeded. The final floating-navigation build was accepted by App Store Connect on October 6 at 10:58 EDT, completed processing, and was automatically assigned to the existing internal TestFlight group (one tester, the owner). Build-specific testing notes are saved. The build has not been submitted to App Review.
