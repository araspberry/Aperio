# iOS 2.1.2 (37) — November 24, 2026

The owner requested upload of the iPad landscape update. App Store Connect showed 2.1.1 Ready for Distribution, so the project and maintained generator were advanced to 2.1.2 (37).

## Changes and validation

- Study Center opens as an adjustable right sidebar on wide landscape iPad windows, beside the reader. The passage picker stays centered over Scripture. Portrait and iPhone retain the bottom drawer.
- Compared all 18,645 recorded build 36 release inputs before the version change: only ReaderView.swift and StudyCenter.swift differed. No app files were added or removed. Scripture and commentary are unchanged; audio remains deferred.
- Simulator layout/rotation/resize tests passed on iPad Pro 13-inch and iPad mini. Existing verse commentary/drawer regression passed on iPhone 16e. Live iPad preview visually verified. See IPAD-LANDSCAPE-STUDY.md for exact checks and limitations.
- Signed Release archive succeeded: artifacts/Aperio-2.1.2-37.xcarchive. Log: artifacts/archive-37.log.
- Archived app verified as com.aperio.bible, version 2.1.2, build 37, with no background audio mode or bundled audio-related paths. All recorded inputs still matched after archiving.
- Release input hashes: artifacts/release-37-inputs.json. Export/upload options: artifacts/UploadOptions37.plist. Upload log: artifacts/upload-37.log.

## App Store Connect preparation

Created the 2.1.2 draft and saved new release notes and reviewer instructions for the landscape layout. Retained the existing listing, contact information, automatic release after approval, immediate rollout, and ratings. No final App Review submission has been made for this update.

## Upload status

Upload succeeded on November 24, 2026 at 22:12:29 local time; xcodebuild reported EXPORT SUCCEEDED (exit 0). Apple processing completed by 22:18 local time. TestFlight displayed build 37 as Ready to Submit. Apple build ID: e48b6086-a8cd-4318-ba01-5d38ea49972c. Selected build 37 for the 2.1.2 distribution draft and saved; the build row shows 37 / 2.1.2 and Save is disabled. Version remains Prepare for Submission; Add for Review has not been clicked. Screenshot: artifacts/build37-app-store-connect.jpg.

Apple issued a non-blocking future SDK warning: starting April 2027, uploads will require the iOS 27 SDK / Xcode 27 or later. This upload used iOS 26.2 SDK and was accepted.

## Screenshot refresh and resubmission — November 24, 2026

The owner submitted build 37 at 22:20 local time, then requested replacement of the first-build App Store screenshots. Verified all 18,645 release-37 input files still matched before capturing the current app. No source, version, or binary change was made.

Apple locked screenshot edits while Waiting for Review. Canceled that submission (49285364-d0c6-4428-8a9c-de6077919df0), replaced the listing images, and resubmitted the same 2.1.2 (37). Final App Store Connect UI showed **1 Item Submitted**, **2.1.2 Waiting for Review**, and **Draft Submissions (0)**. The final draft summary explicitly identified 2.1.2 (37). Automatic release after approval and immediate rollout remain unchanged.

Uploaded five current iPhone scenes (reader, Commentary, word study, passage picker, home) at both 1206×2622 and 1320×2868. Uploaded three landscape iPad scenes (Study Center sidebar, Insight sidebar, reader) at 2752×2064. Removed old selected images from the medium-iPhone and primary-iPad galleries; those older assets remain in Apple's Asset Library. Checked other iPhone/iPad display galleries: no custom older images override the new inherited sets; optional iPhone Duo has no assets. Verified uploaded gallery counts and inspected all new scenes.

Capture files and SHA-256 manifest: artifacts/appstore-37/. Gallery proof: iphone-gallery-uploaded.jpg and ipad-gallery-uploaded.jpg. New images will appear publicly with approval and release of 2.1.2. Audio narration remains deferred.
