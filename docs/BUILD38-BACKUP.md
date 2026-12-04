# Build 38 source backup

Version: 2.1.3 (38). Bundle: `com.aperio.bible`.
Repository: https://github.com/araspberry/Aperio
Branch: `ios-rebuild`. Release tag: `ios-v2.1.3-build38`.

On December 4, 2026, all 18,650 recorded app and Xcode project inputs matched the SHA-256 manifest captured for the archive uploaded to Apple on November 25. The manifest is preserved in `docs/BUILD38-SOURCE-SHA256.json`. App source and bundled content were not changed for this backup. Tests, project-generation tooling, and release documentation accompany the source.

## Restore

Clone the repository and check out `ios-v2.1.3-build38`. Open `Aperio.xcodeproj` in Xcode; the project specifies version 2.1.3, build 38, and iOS 17 or later. Use an Apple development account authorized for the app's team to sign a device/archive build. Run core tests with:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```

Verify the archived source inputs from the repository root:

```sh
python3 - <<'PY'
import hashlib, json
from pathlib import Path
manifest = json.loads(Path('docs/BUILD38-SOURCE-SHA256.json').read_text())
bad = [name for name, expected in manifest.items()
       if not Path(name).is_file()
       or hashlib.sha256(Path(name).read_bytes()).hexdigest() != expected]
assert not bad, '\n'.join(bad)
print(f'All {len(manifest):,} release inputs match build 38.')
PY
```

## Backup scope

This is the complete native release source and bundled-resource backup. It excludes signing certificates, provisioning profiles, Apple private keys, OAuth/server secrets, user data, generated build directories, and private editorial working files. Deferred audio experiments are not release inputs and remain outside this release commit.

The hosted website/backend, its deployment settings, and its databases are separate from this native source repository. Restore their existing services and secrets separately to operate sign-in, study sync, NLT access, and email signup. No private service keys are required in the native app source.

The signed distribution archive and IPA remain in the local ignored `artifacts/` directory (`Aperio-2.1.3-38-marker.xcarchive` and `export-38-marker/Aperio.ipa`) and are not published in this public repository. See `RELEASE-2.1.3-build38.md` for upload, review, and privacy-disclosure history.
