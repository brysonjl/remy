# Release 0.4.1 (early beta prerelease)

Published on 2026-12-14 as GitHub prerelease
[`v0.4.1`](https://github.com/brysonjl/remy/releases/tag/v0.4.1). It fixes
Parakeet v3 and Parakeet Ultra being shown as not downloaded after every
relaunch, and Delete leaving their files on disk (PR #29).

FluidAudio's `AsrModels.downloadAndLoad(to:)` writes to
`<parent>/<Repo.folderName>`, which drops `-coreml`. Remy checked, loaded and
deleted the `-coreml` folder instead. Remy now uses FluidAudio's folder names
for both models, so existing downloads are found without downloading again.

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `6f7ab816c1a004b854523ce887d72f790cb095de` (tag `v0.4.1`) |
| Version / build | 0.4.1 / 9 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.2 (27B52), macOS SDK 27.2 |
| DMG | `Remy-0.4.1-arm64.dmg`, 24,063,383 bytes |
| DMG SHA256 | `53b9333be1faefb7d7302f21c99fd4acc1161ae90205c7719fad9e89263f1021` |
| Update ZIP | `Remy-0.4.1-arm64.zip`, 24,778,204 bytes |
| ZIP SHA256 | `5c91249f8bf97300bf9f95c351b3d3fd17e5f508db02e515f5155b9cd773103b` |
| Appcast SHA256 | `8eb7b5566e3f28b88533664d99844c09a1e9c60fe97e7fc18289186764e07270` |
| Lockfile SHA256 | `4383bccd7fc32976e1c5dbdde45b5a47244a6b279584b444ebce13c21e03ea00` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

All hard gates in `release-macos.sh` passed for build 9 on the first attempt:

- Clean committed tree, toolchain preflight and locked package/artifact
  verification.
- Trust injection from the committed public key; Developer ID signing; sparkle-policy
  bundle checks.
- App notarization **Accepted**, stapled and validated; Gatekeeper accepted the app.
- Update ZIP made from the stapled app; its extracted copy passed stapler,
  codesign, the verifier and Gatekeeper; signed with the owner's EdDSA key.
- DMG notarization **Accepted**, stapled and validated. Mounted DMG: app
  signature, architecture and Gatekeeper assessment passed
  (`source=Notarized Developer ID`).

After publication, the DMG and ZIP downloaded from the release URLs matched the
SHA256 values above, and the tag resolved to the source commit. The downloaded
ZIP's EdDSA signature verified. `https://brysonjl.github.io/remy/appcast.xml`
served the appcast with the SHA256 above (`gh-pages` bbef14f), and the download
site's DMG link for 0.4.1 resolved to the published DMG.

## Source checks

PR #29: the new folder-name test fails on the old names and passes with the fix;
full suite 1253 tests, 0 failures (60 skipped); hosted Xcode 27.1 validation
passed. A signed Remy Dev build was run against a Parakeet v3 download already
in `Models/parakeet-tdt-0.6b-v3`. Before the fix, launch preparation stopped
with `isReady=false`. After it, the model loaded from disk with `isReady=true`,
and nothing was downloaded.

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
The fix was checked live in a Debug Remy Dev build, not in the release build.
Parakeet Ultra was covered by the unit test only. Not yet exercised: a clean
account or second Mac, macOS versions other than the build machine's,
uninstall, the destination matrix, and fault and soak testing.
