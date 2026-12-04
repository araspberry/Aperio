# BSB audio preview — November 12, 2026

Local iOS preview only. No archive, version bump, store upload, public deployment or Android release.

Bob Souer's BSB chapter recordings are streamed from https://openbible.com/audio/souer/. The publisher explicitly dedicates this narration (along with Souer and Hays) to CC0: https://bereanbible.com/audio/.

The bundled bsb-audio.json maps the publisher's actual filenames to Aperio's zero-based book indexes and one-based chapter numbers. All 1,189 keys were compared with the bundled Bible across all 66 books; no missing or extra chapters.

Reader controls include play/pause, 15-second skip, scrubber, playback speed, chapter download, saved confirmation, and confirmed deletion. Audio is BSB only, and starts at the beginning of the chapter, not the selected verse. Network errors are displayed. Manual chapter changes stop playback; automatic progression starts the next chapter and keeps the reader aligned. Audio continues while Study Center is open and while the app is backgrounded or the phone is locked. Leaving the reader for another app page or changing translation stops audio. Background audio mode, Now Playing metadata, play/pause, 15-second skip and scrubbing commands are configured. Calls interrupt audio, with system-approved resumption; disconnecting headphones pauses it.

Offline files reside in Application Support/BSBAudio, excluded from iCloud backup. Only completed successful audio responses move into permanent storage. A saved chapter is played from its local file; downloads persist across launches. This first version offers chapter downloads, not bulk book/whole-Bible download. No AI generation or re-recording is involved.

Validation: full catalog coverage comparison passed. Simulator build compiled successfully as part of the UI-test run. The first run exposed a missing content shape on the expand button; fixed. The corrected UI test passed, confirming chapter download, availability after app relaunch, play/pause controls, and chapter-change reset. Log: /tmp/aperio-audio-test2.log. A final run adds an explicit elapsed-time advancement assertion.

Final test passed: saved local recording advanced its elapsed playback time, paused, and reset correctly on chapter navigation. `/tmp/aperio-audio-final-test.log` reported TEST SUCCEEDED. Preview reopened at Psalm 117 with the saved recording. No network-disabled/airplane-mode device test was performed; local-file selection and persistence were checked in the simulator.

## Narrator selection
User chose Bob Souer after auditioning Gilbert, Souer and Hays. Catalog replaced with all 1,189 verified Souer chapter filenames. Souer filenames lack the previous `_G` suffix, so previously downloaded Gilbert files cannot be mistaken for the new narrator. Existing files are preserved; no public release.

Bob Souer verification passed: narrator credit assertion, chapter download, persistence after relaunch, elapsed playback advancement, pause, and chapter-change reset. `/tmp/aperio-souer-test.log`: TEST SUCCEEDED. Simulator reopened at Psalm 23. Build remains local only.

## Continuous playback and intentional expansion

Continue-to-next-chapter defaults on with a toggle in the details. Reaches the next book at chapter boundaries, and stops after Revelation 22. Progression runs in the audio controller, not a foreground SwiftUI task. Downloaded chapters use local files; subsequent chapters without downloads stream and may incur carrier data charges. No bulk download or automatic background downloading is implied.

The play button does not expand details. Only the 44-point arrow target expands/collapses narrator, speed, download controls and the data-use note. Errors remain visible even while collapsed. UI validation is recorded below when complete. Physical-device lock-screen and phone-call behavior still require a device check before release.

Validation completed: both `testBSBAudioDownloadAndPlayback` and `testContinuousBackgroundAudio` passed in iPhone 17 Pro simulator. The latter verifies Play leaves details collapsed, arrow opens them, playback advances, seeking near the real end of Psalm 117 followed by backgrounding advances to Psalm 118 and stays playing, and arrow collapses controls. Log `/tmp/aperio-background-audio-test.log` reports TEST SUCCEEDED. No archive, version bump or publication.

## Speaker entry point
The reader now starts with a 44-point speaker button beside the passage picker. It reveals/hides the compact audio bar without starting or stopping playback. Filled speaker indicates active/loading audio. Playback details still expand only via the bar's arrow. Reduced Motion is honored for the reveal transition. Download and continuous-background tests now exercise the hidden-first entry point and hiding while playing.
The player can also be revealed while Study Center is open; it occupies its own area above the reading/study space. The initial download regression test expected the bar to remain visible after a fresh external passage link; updated it to reveal via speaker when the link creates a new reader view. The continuous-background/hide-while-playing check passed on that initial run.
Final speaker preview validation: both download/playback and continuous-background tests passed (`/tmp/aperio-speaker-final-test.log`, TEST SUCCEEDED). Simulator reopened to John 14. No archive, store upload or public deployment.
