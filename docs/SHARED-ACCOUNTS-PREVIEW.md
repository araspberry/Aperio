# Shared accounts preview — November 24, 2026

Apple and Google sign-in are implemented locally, with notes, highlights, and bookmarks synced to the Aperio website. The website is deployed as Sites version 60 (source 972f693ea0aaa5a0c0de78669171814d39b9c11e), environment revision 7. Shared authentication is enabled. Existing ChatGPT records remain separate.

Native validation: 48 core tests pass; simulator build succeeds. Signed simulator build installed on iPhone 17 Pro F94E7BC9-8147-43D1-A576-8784BE142410. Account screen shows Apple and Google with no storage error. Unsigned simulator builds cannot exercise Keychain correctly; use normal simulator signing (CODE_SIGN_IDENTITY=-, CODE_SIGNING_ALLOWED=YES).

Website verification completed November 25: owner confirmed both Apple and Google sign-in work on Sites version 59, and the signed-in Account state was observed. Native Google sign-in completed successfully, with account email and sync-success status observed; owner confirmed it works. Native Apple sign-in is now verified by owner confirmation and the simulator’s signed-in account/sync-success state. Live Google note round trip and website-to-app olive highlight verified. Test note “Sync test” remains on Psalm 23:6. Native bookmark retained after saving. Offline merge/conflict behavior is covered by core tests; native Apple sign-in and initial sync also succeeded. Do not equate passing local tests or the visible sign-in buttons with successful provider login.

Native version advanced to 2.1.3 (38); signed simulator build, Release archive, and App Store IPA export succeeded. Build 38 uploaded successfully November 25 at 00:37:17 America/New_York; Apple processing began. No App Review submission performed. See RELEASE-2.1.3-build38.md. Existing unrelated native edits were preserved. Before a new release, update App Store privacy answers for optional synced user content and account identifiers; current privacy manifest and website policy now describe sync.

Data scope: native prayers, reading/journey progress, quiz scores, and settings remain local. Guest study is kept separately; import notes explicitly after signing in. Hosted account deletion is implemented with Apple token revocation; test fixtures cover isolation, encrypted retention, interrupted deletion, and racing saves.

Provider setup: Supabase hfohwyqoemeyittatswu; Apple web Services ID com.aperio.bible.web, native com.aperio.bible. Apple key C9XN2FZHGX. Secrets are stored in Sites server-only environment settings, not source or client bundles. Supabase web OAuth secret expires May 24, 2027 at 04:32 UTC. One-time reminder created for May 9, 2027 at 9 a.m. America/New_York, automation id renew-aperio-apple-sign-in-secret.

Private setup files remain under /private/tmp until live checks are complete. Do not print credential contents. Keep the Apple private key and encryption key available securely for future renewal/decryption; hosted secret values are not returned in plaintext.
