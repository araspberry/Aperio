# Quiz color preview — November 8, 2026

The owner requested a more colorful, inviting quiz area immediately after reviewing the iOS NLT preview. This change is limited to the native iPhone/iPad preview in `HomeView.swift`; the website and Android app are unchanged.

- The Home invitation uses an apricot, cream-gold and mint gradient, a deep teal action, and the daily passage reference. Following the owner's visual feedback, the large decorative book graphic was removed and its reserved space collapsed.
- The quiz sheet repeats those colors in its header and uses terracotta, teal and gold question accents. A short progress indicator tracks questions explored without introducing a timer or competitive scoring.
- Answer choices identify correct answers and selected answers with both symbols/text and color. Explanations and passage navigation remain available; existing local quiz score storage is preserved.
- Existing typography, graphite header, olive accents elsewhere, and floating navigation are preserved. No animation was added.

Validation: iPhone 17 Pro simulator debug build passed (`/tmp/aperio-quiz-colors-build.log`); the updated app was installed and launched. `git diff --check` passed. Computer-use gestures did not scroll the simulator, so the quiz itself was not visually or interactively verified during this change. No new automated tests were added for the visual refresh. Review the card below the three featured threads on Home, then open the quiz.

The mobile release hold remains. No archive, distribution package, build-number change, or store upload was made.
