# Release 0.4.3 (early beta prerelease)

Published on 2026-12-15 as GitHub prerelease
[`v0.4.3`](https://github.com/brysonjl/remy/releases/tag/v0.4.3). It keeps
Nemotron models detected after a restart (PR #32, from @jellis206), makes
keyed shortcuts need their exact modifiers (PR #33, from @jellis206), and
drops a false cancel-shortcut conflict warning (PR #34).

FluidAudio 0.18.6 downloads `encoder/encoder_int8_v2.mlmodelc` for the English
Nemotron streaming presets and `encoder_v2.mlmodelc` for the 560, 1120 and
2240 ms Multilingual tiers, and skips the older encoders. Remy's on-disk check
still required the older files, so after a relaunch those models showed as not
downloaded. Remy now accepts either encoder. A review of every other model
choice (Parakeet v2, v3, Ultra and Compact, Parakeet EOU, SenseVoice, Cohere
Transcribe 2.0 Nano) found each check already matching the files FluidAudio
downloads.

`HotkeyService` matched keyed shortcuts with a superset rule, so extra modifiers
(for example ⌃⌘Space, macOS Emoji & Symbols, on a ⌘Space shortcut) still fired
them. Keyed shortcuts now use the exact rule of modifier-only and cancel
shortcuts, and the macro fallback from 0.4.2 rejects a reported side that does
not match. `ConflictDetector` now compares two keyed shortcuts on the same key
exactly, so it no longer reports conflicts that cannot occur.

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `fef1cff75383cf4a186aeae10346a9a7e77b3c0f` (tag `v0.4.3`) |
| Version / build | 0.4.3 / 11 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.2 (27B52), macOS SDK 27.2 |
| DMG | `Remy-0.4.3-arm64.dmg`, 24,067,092 bytes |
| DMG SHA256 | `79e19ce52ad504e6022d8b3b67b8d84792450ae9d633d3dcf55108d89d05845b` |
| Update ZIP | `Remy-0.4.3-arm64.zip`, 24,783,426 bytes |
| ZIP SHA256 | `d0586a880cc99b72bc685ee72cdb91f35c3786b5b38a8d8d3847b5cc86abd8c7` |
| Appcast SHA256 | `cfba0b2b74a00905c6299c6ee6127147994cde4c40ab66e01160ac0f2897c115` |
| Lockfile SHA256 | `4383bccd7fc32976e1c5dbdde45b5a47244a6b279584b444ebce13c21e03ea00` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

The first run for build 11 passed every hard gate:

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
served the appcast with the SHA256 above (`gh-pages` 06818cd, pushed by the
owner), and the download site's DMG link for 0.4.3 resolved to the published DMG.

## Source checks

PR #32 adds two `RemyParakeetAssetsTests` covering the new and older encoder
layouts for English and Multilingual Nemotron. PR #33 adds two `MacroHotkeyTests`
(extra Control, Shift, Option, fn or opposite-side Command rejected; a bare-key
shortcut rejected with an added modifier; key-up still releases). PR #34 adds a
`CancellationTests` case for exact keyed conflicts. Full suite on the source
commit: 1263 tests, 0 failures (60 skipped). Hosted validation on the source
commit passed (Xcode 27.1 full validation and source/release-gate checks).

Before merging PR #33, a Debug build was checked live on the build Mac with
logged event flags. ⌘→ and F5 shortcuts fired; ⇧⌘→ did not fire a ⌘→
shortcut. macOS reports the fn flag on arrow and F keys, and the shortcut
recorder stores it, so those shortcuts keep matching under the exact rule.

## Live check of the Nemotron fix

On the build Mac, the English Nemotron **Balanced (1120 ms)** preset was
downloaded fresh in 0.4.2. FluidAudio installed only
`encoder/encoder_int8_v2.mlmodelc`. After a relaunch, 0.4.2 showed **Setup
needed** and asked for a speech model download, which reproduced the bug. The app
was then updated in place to 0.4.3 through **Check for Updates…**. 0.4.3 showed
the preset as installed (**Loads on first dictation**) without downloading it
again: the model files kept their original timestamps.

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
Not yet exercised: a clean account or second Mac, macOS versions other
than the build machine's, uninstall, the destination matrix, and fault and soak
testing.
