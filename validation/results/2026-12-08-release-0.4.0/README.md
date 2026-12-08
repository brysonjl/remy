# Release 0.4.0 (early beta prerelease)

Published on 2026-12-08 as GitHub prerelease
[`v0.4.0`](https://github.com/brysonjl/remy/releases/tag/v0.4.0). It adds
Cohere Transcribe 2.0 Nano as an on-device speech model and moves FluidAudio
from 0.17.5 to 0.18.6 (PR #21). It also stops a cleanup model from being prepared
twice when two callers overlap (PR #22). It is the first release offered in place
through the published update feed.

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `12f13a7f0e824f66c141f31b174639432fcd3e23` (tag `v0.4.0`) |
| Version / build | 0.4.0 / 8 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.2 (27B52), macOS SDK 27.2 |
| DMG | `Remy-0.4.0-arm64.dmg`, 24,063,318 bytes |
| DMG SHA256 | `10cfa1eb259acf2b202baed6aa807e14db94711b22182f0b88a50614b754f393` |
| Update ZIP | `Remy-0.4.0-arm64.zip`, 24,778,068 bytes |
| ZIP SHA256 | `1a1e4d6a118c558e9d9fedaa4565b4b7d3a4d266a31e1a12aeaee351942d7572` |
| Appcast SHA256 | `f740147ab16a37159cf8cd61a0814c2ae311bc2cbfdae7718b6ecd72f688d9b3` |
| Lockfile SHA256 | `4383bccd7fc32976e1c5dbdde45b5a47244a6b279584b444ebce13c21e03ea00` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

All hard gates in `release-macos.sh` passed for build 8:

- Clean committed tree, toolchain preflight and locked package/artifact
  verification, including the NemoTextProcessing v0.3.4 archive.
- Trust injection from the committed public key; Developer ID signing; sparkle-policy
  bundle checks.
- App notarization **Accepted**, stapled and validated; Gatekeeper accepted the app.
- Update ZIP made from the stapled app; its extracted copy passed stapler,
  codesign, the verifier and Gatekeeper; signed with the owner's EdDSA key.
- DMG notarization **Accepted**, stapled and validated. Mounted DMG: app
  signature, architecture and Gatekeeper assessment passed
  (`source=Notarized Developer ID`).

Two earlier attempts at build 8 stopped before producing a candidate. One found
a stale v0.3.1 NeMo archive in the local download cache under the same file
name. The other failed while the build Mac's session was locked: the notary
keychain profile and Finder's DMG layout script were unavailable. Neither
produced or published an artifact.

After publication, the DMG and ZIP downloaded from the release URLs matched the
SHA256 values above, and the tag resolved to the source commit. The downloaded
ZIP's EdDSA signature verified. `https://brysonjl.github.io/remy/appcast.xml`
served the appcast with the SHA256 above (`gh-pages`).

PR #21 records the source checks for the FluidAudio upgrade and the repeated
third-party notice review: 1252 tests, 0 failures, plus a live Cohere
transcription check.

## Manual checks

- The maintainer's Mac, running 0.3.0 (build 7), used **Check for Updates…**, was
  offered 0.4.0 through the published feed and installed it in place. The
  installed app reports 0.4.0 (8), passes a strict signature check and is
  accepted by Gatekeeper (`source=Notarized Developer ID`).
- This was the first update offered by 0.3.0 itself. Its update window showed no
  "automatically download and install" option, confirming
  `SUAllowsAutomaticUpdates` false in a shipped build.

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
Cohere Transcribe 2 Nano is a beta alternative, and its downloads are not pinned
(see the [model release policy](../../../docs/engineering/model-release-policy.md)).
Live microphone dictation with Cohere was not tested in the release build.
Not yet exercised: a clean account or second Mac, macOS versions other than the
build machine's, uninstall, the destination matrix, and fault and soak testing.
