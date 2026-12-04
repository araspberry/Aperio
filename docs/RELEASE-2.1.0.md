# iOS 2.1.0 (34) — November 12, 2026

The owner explicitly authorized publishing the approved updates on November 12. This supersedes the earlier iOS preview/package hold for this release. Android and the website are not being released in this task; the commentary-writing automation remains paused. Editorial provenance and human-review statuses are unchanged.

## What's New

Listen, read, and explore Scripture with more ease.

• Listen to the Berean Standard Bible narrated by Bob Souer, with continuous chapter playback, background listening, playback speed controls, and chapter downloads for offline listening.
• A new speaker beside the passage picker reveals audio controls when you need them.
• Read the New Living Translation online alongside the offline BSB.
• Explore verse-by-verse commentary throughout the Bible in a refreshed Study Center, with Commentary, Insight, Lexicon, and additional study tools.
• Tap linked BSB words for Hebrew and Greek definitions without leaving your reading.
• Enjoy a unified book, chapter, and verse picker, steadier reading layout, refreshed quizzes, and clear confirmation when saving your name.

## Review notes

No sign-in is required. BSB Scripture, commentary, and study resources are bundled. NLT requires an internet connection through Aperio's server; the publisher API key is not in the app and NLT chapters are not saved for offline use. BSB word alignment is not represented as NLT alignment.

To listen: open Bible in BSB, then tap the speaker beside the passage picker. Tap Play. The arrow on the audio bar reveals playback speed, position, chapter download, narrator credit, and streaming information. Audio continues into the next chapter and while the app is backgrounded. Downloading is user-initiated per chapter. Narration is Bob Souer's BSB recording, dedicated to the public domain by the publisher at https://bereanbible.com/audio/.

Study Center opens from the centered bottom pill. It can be resized and scrolled. Commentary contains saved verse notes; Insight contains chapter commentary. No reading or study action generates AI content.

Account is a local profile and backup screen. Notes, highlights, prayer journal, and reading data remain on the device; this update does not add cross-device account synchronization. Email signup is optional and separate from daily local phone notifications.

Giving remains the existing US-storefront-only external website flow. It does not sell or unlock app features. No live payment was made during release checks.

## Verification and release status

- Public Apple lookup confirmed released version 2.0.2 before preparing this update.
- 39 Swift core tests passed; 14 import/pipeline tests passed.
- Commentary audit: 66 books, 1,189 chapters, 31,102 verse slots; no coverage gaps. Owner-imported text remains distinct from independently reviewed notes.
- UI checks: all 16 release scenarios have passed across the initial run and focused reruns, including BSB playback/downloads/automatic advancement, background playback, NLT, commentary navigation, word study, giving handoff, notifications, passage selection, reader scrolling and verse-number sizing. Outdated assertions expecting the removed global menu and old verse-number elements were corrected to match the approved UI. Logs: /tmp/aperio-release-ui.log and /tmp/aperio-release-ui-rerun.log.
- Full-height Study Center accessibility was tightened: the Scripture content group is now hidden from accessibility while fully covered, and restores when the drawer closes or lowers. The regression check passed, as did saved notes/highlights/prayers and their persistence after relaunch. The same scenario's final book-introduction navigation used an outdated text-child lookup; changed to the picker's stable identifiers. The complete native reading/personal-data/introduction scenario then passed (53.089 seconds, zero failures). Logs: /tmp/aperio-release-accessibility-2.log and /tmp/aperio-release-final-ui.log.
- Final unsigned Release compilation passed after the accessibility correction: artifacts/release-34-compile.log. artifacts/release-34-inputs.json records SHA-256 hashes for 18,647 release source/content/project files.
- Release compilation succeeded but archive signing failed with errSecInternalComponent. Read-only keychain settings check returns SecKeychainCopySettings / username or passphrase incorrect, while the existing Apple Development identity is valid. Same local keychain failure was resolved by restarting the Mac on October 13. No keychain reset, certificate creation/revocation, or access changes performed. Evidence: artifacts/archive-34.log.
- App Store Connect sign-in restored. Created 2.1.0 (Prepare for Submission), saved updated description, What’s New, and reviewer notes. Automatic release after approval remains selected; existing rating preserved. No build selected or submitted. Evidence: artifacts/app-store-2.1.0-prepared.jpg.
- Signed archive retried after browser sign-in; still failed at CodeSign with errSecInternalComponent. Evidence: artifacts/archive-34-retry.log. No certificate or keychain changes performed.
- Physical-device lock-screen and phone-interruption testing has not been performed. Simulator background/audio checks are covered by automated tests.
- No successful upload, review submission, or public availability is claimed yet.

## Exact resume point

1. All targeted checks are complete. Final UI result: build-simulator/Logs/Test/Test-Aperio-2026.11.12_20-01-25--0500.xcresult; /tmp/aperio-release-final-ui.log reports TEST SUCCEEDED.
2. Owner must restore the Mac signing key access. App Store Connect is now signed in and 2.1.0 metadata is saved. The earlier identical keychain error cleared after a Mac restart; do not revoke or replace existing certificates just to retry.
3. Re-run the signed archive for 2.1.0 (34), then export/upload through the existing automatic distribution configuration. Archive path: artifacts/Aperio-2.1.0-34.xcarchive. Prior known upload configuration: artifacts/UploadOptions33.plist.
4. Confirm Apple processing; select build 34 for version 2.1.0, enter the notes above and review the listing's required items before submitting the authorized update. Record exact Apple status. Do not claim public availability before Apple approves/releases it.

## Post-restart release attempt — November 12

- Restart resolved local signing. Signed archive succeeded: artifacts/archive-34-postrestart.log and artifacts/Aperio-2.1.0-34.xcarchive. Confirmed com.aperio.bible, 2.1.0 (34). All 18,647 source/content/project hashes still match the checked release manifest.
- Upload/export attempted through the existing automatic App Store distribution configuration (artifacts/UploadOptions34.plist).
- Apple blocked distribution with `Unable to process request - PLA Update available`, followed by `No signing certificate "iOS Distribution" found`. Export exited 70; no upload completed. Evidence: artifacts/upload-34.log. Agreement acceptance must be performed by owner, then retry export; do not revoke existing certificates.
- Chrome control is unavailable in this chat after restart. No additional App Store UI mutations this attempt. 2.1.0 listing and notes were saved in the preceding turn; no build selected or review submission confirmed.
- Next action: owner reviews/accepts updated Apple Developer Program License Agreement at developer.apple.com/account. Then retry xcodebuild -exportArchive using the already signed archive and UploadOptions34.plist, allowing provisioning updates. Confirm upload and processing before selecting build/submitting.

## Agreement acceptance retry — November 12

Owner confirmed the updated agreement was accepted. Automatic distribution signing then succeeded and upload began using the checked 2.1.0 (34) archive. Current attempt log: artifacts/upload-34-agreement-retry.log. As of this checkpoint Apple is analyzing the package; upload completion and processing are not yet confirmed.

## Transfer retry — November 12, 20:21 local

The agreement retry reached upload analysis, then repeatedly timed out and reported `Checksums do not match` while transferring the generated asset-description XML. It did not finish uploading. Stopped that stuck attempt with SIGINT (exit 130), preserving the signed archive and all release inputs. Started a fresh export/upload from the same checked archive; log: `artifacts/upload-34-transfer-retry.log`. No version change, source change, certificate revocation, or review submission. Owner asked to keep working while away.

## Upload confirmed — November 12, 20:22:53 local

Fresh export/upload succeeded (exit 0). Apple reported `Uploaded package is processing.`, `Upload succeeded.`, `Uploaded Aperio`, and `EXPORT SUCCEEDED`. Evidence: `artifacts/upload-34-transfer-retry.log`; distribution log bundle `/var/folders/w2/682fgmg959j08v2r650lh1gr0000gn/T/Aperio_2026-11-12_20-21-08.086.xcdistributionlogs/`. The transfer error was resolved by retrying the same checked archive.

### Current resume point (supersedes earlier blockers)

- Version 2.1.0, build 34 is uploaded. Processing completion is not yet independently confirmed. No App Review submission or public release is claimed.
- Signing and agreement blockers are resolved. Do not rebuild, bump the version, or revoke certificates for the next step.
- App Store Connect 2.1.0 metadata is saved, but no build attachment is confirmed. After processing, select build 34 in Build, save, Add for Review, then complete the submission confirmation.
- Local Chrome/computer control is unavailable in this chat. Browser runtime reported local access unavailable. Connected remote-browser profile has no Apple sign-in; no available App Store Connect plugin was found. Do not extract Chrome cookies or private authentication data to bypass that limitation. Final UI submission requires restored browser control or the owner.
