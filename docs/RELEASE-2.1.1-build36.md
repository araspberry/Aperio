# iOS 2.1.1 (36) — November 17, 2026

Owner requested a new Apple build after correcting the Study Center toolbar.

## Change

Commentary tab uses a single line with font scaling to fit. Tool columns have equal flexible widths and top alignment so the icons remain aligned. Commentary body text is unchanged. Audio narration remains deferred.

Apple showed 2.1.0 (35) Ready for Distribution on November 17, so this patch increments the version to 2.1.1 and build to 36 in the project and maintained generator.

## Validation

- Debug simulator build passed; installed on iPhone 16e and visually verified at Psalm 103:2 that Commentary fits one line and the icons align.
- Compared all 18,645 build 35 release inputs before version bump: only Aperio/Views/StudyCenter.swift differed. All Scripture and commentary content is unchanged.
- Signed Release archive succeeded: artifacts/Aperio-2.1.1-36.xcarchive. Log: artifacts/archive-36.log.
- Archived app reports version 2.1.1, build 36; no background audio mode. Release inputs recorded in artifacts/release-36-inputs.json.
- Upload succeeded at 10:31:19 local November 17 (exit 0, EXPORT SUCCEEDED), using artifacts/UploadOptions36.plist; log artifacts/upload-36.log. Apple reported that the uploaded package is processing. No bundled audio-related paths were found.

App Review submission completed November 17, 2026; see confirmation below.

App Store Connect → TestFlight → Build Uploads visibly confirmed Version 2.1.1, Build (36), Processing, created Nov 17, 2026 at 10:31 AM. Upload is complete; Apple processing and App Review submission are separate remaining steps.

## Submission confirmation

Created version 2.1.1 and updated What’s New and reviewer notes for the toolbar-only patch, retaining the no-narration disclosure. Build 36 (Apple build ID fe7b965a-69c3-44b8-b9cc-57cc5aa41a5e) was selected and saved. The owner completed submission while working in the same Apple tab. Observed Apple’s “1 Item Submitted” confirmation and the version form listing 2.1.1 (36). Submission ID: 5d0f3acf-2f44-49d8-b09d-a20830a9fa21. Automatic release after approval, immediate rollout, and existing ratings remain selected. This confirms submission, not approval or release.
