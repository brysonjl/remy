# Release 0.4.2 (early beta prerelease)

Published on 2026-12-14 as GitHub prerelease
[`v0.4.2`](https://github.com/brysonjl/remy/releases/tag/v0.4.2). It lets
keyboard macros trigger shortcuts that were recorded with left/right modifier
sides (PR #28, from @houllette).

The shortcut recorder stores the device-specific side flags of a physical
keypress, such as left Control + left Command + M. A macro or automation tool
that sends M with only the generic Control and Command flags matched no
shortcut. When the usual matching finds nothing, `HotkeyService` now accepts a
key press with missing side information if exactly one recording or transform
shortcut fits. The modifier groups must match exactly, a reported side still
counts, and a generic flag cannot satisfy a shortcut that needs both sides.
Modifier-only shortcuts and the cancel shortcut are unchanged.

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `dcfaf2100421b106ef7027f6a776f22d7bd05d6d` (tag `v0.4.2`) |
| Version / build | 0.4.2 / 10 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.2 (27B52), macOS SDK 27.2 |
| DMG | `Remy-0.4.2-arm64.dmg`, 24,065,440 bytes |
| DMG SHA256 | `affa4b615e4e1620157068b0f2513297d6a18573f76ac5ac0032a5199443fe7e` |
| Update ZIP | `Remy-0.4.2-arm64.zip`, 24,780,071 bytes |
| ZIP SHA256 | `f2164c443a74e0b3b4e9acc404166c0b0408d9a44d063aa4cf129cebc454269c` |
| Appcast SHA256 | `77a3609f4b2cb6d0ce9b3462fb0ef71f2e854b55a40535394c1aae01d4956119` |
| Lockfile SHA256 | `4383bccd7fc32976e1c5dbdde45b5a47244a6b279584b444ebce13c21e03ea00` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

The first attempt for build 10 stopped at Developer ID signing with "The
timestamp service is not available", during a brief network outage. It
promoted no candidate. The rerun of the same version and build passed every
hard gate:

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
served the appcast with the SHA256 above (`gh-pages` 42e7ea2, pushed by the
owner), and the download site's DMG link for 0.4.2 resolved to the published DMG.

## Source checks

PR #28 adds five `MacroHotkeyTests`: one toggle per press with autorepeat and
both release orders, no match for a missing or extra modifier or a contradicting
side, no two-sided match from one generic flag, precedence of an existing
generic match, and no match when a left and a right shortcut both fit. Full
suite on the source commit: 1258 tests, 0 failures (60 skipped). Hosted
validation on the source commit passed (Xcode 27.1 full validation and
source/release-gate checks).

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
The fix was checked with synthetic events in unit tests only. It has not been
confirmed on the macro keyboard that prompted it, because that device's macro
slot was empty during the investigation. Not yet exercised: a clean account or
second Mac, macOS versions other than the build machine's, uninstall, the
destination matrix, and fault and soak testing.
