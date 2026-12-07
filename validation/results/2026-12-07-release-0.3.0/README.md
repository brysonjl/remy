# Release 0.3.0 (early beta prerelease)

Published on 2026-12-07 as GitHub prerelease
[`v0.3.0`](https://github.com/brysonjl/remy/releases/tag/v0.3.0). It adds
auto-paste into terminals and learned paste targets (PR #12), removes the
System Events paste path and its Apple Events entitlement (PR #13), and is the
first release with opt-in in-app updates (PRs #14 and #15).

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `9ccbf767d46b42e145048b1164f3c3135d3d66c0` (tag `v0.3.0`) |
| Version / build | 0.3.0 / 7 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.2 (27B52), macOS SDK 27.2 |
| DMG | `Remy-0.3.0-arm64.dmg`, 22,431,600 bytes |
| DMG SHA256 | `0e75c61dbc958eb7dda08b485f187b1eafc2eb8823d94c033423871401df4567` |
| Update ZIP | `Remy-0.3.0-arm64.zip`, 23,128,210 bytes |
| ZIP SHA256 | `648f799d44d872977ac44c39e0ff6fd2883ca520a80b8eb0f0fff44df3b98ba7` |
| Appcast SHA256 | `adbca24b1dd9118f8d5f0710292e2000dc732b19df07f12b46a13fa80ec753fb` |
| Lockfile SHA256 | `8f72a9d408f6be83aa17962e0671f0322160407f83eacf990e8b464664cf52e1` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

All hard gates in `release-macos.sh` passed for build 7:

- Clean committed tree, toolchain preflight and locked package/artifact verification.
- Trust injection from the committed public key; Developer ID signing; sparkle-policy
  bundle checks (feed URL, EdDSA key, `SUAllowsAutomaticUpdates` false, Sparkle
  framework and helpers signed by the same team with hardened runtime).
- App notarization **Accepted**, stapled and validated; Gatekeeper accepted the app.
- Update ZIP made from the stapled app; its extracted copy passed stapler,
  codesign, the verifier and Gatekeeper; signed with the owner's EdDSA key.
- DMG notarization **Accepted**, stapled and validated. Mounted DMG: app
  signature, architecture and Gatekeeper assessment passed
  (`source=Notarized Developer ID`).

After publication, the DMG and ZIP downloaded from the release URLs matched the
SHA256 values above, the tag resolved to the source commit, and
`https://brysonjl.github.io/remy/appcast.xml` served the appcast with the
SHA256 above (`gh-pages`).

Source checks for the merged changes are in PRs #12–#15 and the
[update rehearsal record](../2026-12-07-update-rehearsal/README.md).

## Manual checks

- The maintainer's Mac, running rehearsal build 0.2.91 (build 6) with automatic
  checks on, was offered 0.3.0 through the published feed, installed it in
  place and relaunched as 0.3.0 (7) with a valid signature and no permission
  prompts. Automatic checks stayed on.
- That update window came from 0.2.91, which predates `SUAllowsAutomaticUpdates`.
  The first update offered by 0.3.0 itself is where the hidden "automatically
  download and install" option gets confirmed.

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
Users on 0.2.1 or earlier must install 0.3.0 from the DMG; a DMG install over
0.2.1 was not repeated for this build (the rehearsal covered 0.2.1 → 0.2.90).
Not yet exercised: a clean account or second Mac, macOS versions other than the
build machine's, uninstall, the destination matrix, and fault and soak testing.
