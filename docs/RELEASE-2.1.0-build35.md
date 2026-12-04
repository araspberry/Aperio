# iOS 2.1.0 (35) — November 13, 2026

Owner requested build 35 without audio narration, deferring audio for a later idea. Scope is iOS only.

## Changes

- Removed the reader speaker toggle, audio controls, player initialization and chapter/audio lifecycle callbacks.
- Removed the audio player source from the app target and the recording catalog from bundled content. Preserved both with previous audio UI tests in `deferred/audio/` outside the app target.
- Removed the background audio capability. Home motion covers remain unchanged.
- Kept 2.1.0, incremented build to 35 in maintained Xcode project and generator.
- Prepared App Store text without narration/listening claims. What's New: `artifacts/whats-new-35.txt`.

## Verification

- Three targeted simulator checks passed: reader without narration, unified passage picker, and verse-by-verse Study Center navigation. Log: `artifacts/build-35-ui.log`.
- Signed archive succeeded: `artifacts/Aperio-2.1.0-35.xcarchive`, log `artifacts/archive-35.log`.
- Inspected archived app: bundle com.aperio.bible, version 2.1.0, build 35; no narration catalog or audio background mode.
- All 18,645 release file hashes match `artifacts/release-35-inputs.json`. Compared with checked build 34: only ReaderView, Info.plist and project changed, with audio source/catalog removed. All other app/content files unchanged.
- Upload started using `artifacts/UploadOptions35.plist`; log `artifacts/upload-35.log`. Upload succeeded at 10:17:03 local November 13 (exit 0, `EXPORT SUCCEEDED`). Apple processing completed sufficiently for build 35 to be selected in the version listing; not yet submitted.
- Revised Description and reviewer notes saved at `artifacts/description-35.txt` and `artifacts/review-notes-35.txt`; applied to Apple and saved November 13.

## Apple status

On November 13, owner explicitly approved withdrawing build 34, replacing it with build 35, updating the listing and resubmitting. Build 34 was withdrawn. Build 35 (Apple build ID `c0b836d2-a86b-4aa9-8b8f-159af95e8eb2`) is selected and saved for version 2.1.0, now Prepare for Submission. Description, What's New and reviewer notes are saved without narration claims; reviewer notes explicitly state narration is deferred. Automatic release after approval and immediate release to all users remain selected.

Clicking Add for Review encountered Apple's Agreement Update notice: “Your paid application agreement is outdated.” No resubmission occurred. Owner must review and accept the updated agreement in App Store Connect → Business before retrying Add for Review and Submit for Review. Agreement was not accepted by the agent. Screenshot: `artifacts/build-35-agreement-blocker.png`.

## Submission completed

Owner confirmed the updated agreement accepted November 13. Retried Add for Review successfully. The final draft explicitly listed 2.1.0 (35). Submitted for Review and observed both “1 Item Submitted” and “2.1.0 Waiting for Review”. Build 35 is now submitted without narration; not yet approved or released. Screenshot: `artifacts/build-35-submitted.png`. Automatic release after approval remains selected.
