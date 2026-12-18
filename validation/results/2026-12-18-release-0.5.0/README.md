# Release 0.5.0 (early beta prerelease)

Published on 2026-12-18 as GitHub prerelease
[`v0.5.0`](https://github.com/brysonjl/remy/releases/tag/v0.5.0). It makes Remy
easier to set up and use: a setup assistant for new installs (PR #37), a Home
page with the remaining settings grouped under Advanced and plainer menu bar
wording (PR #38), tidy-up that switches with a language change and honest
progress wording for downloads (PR #39). The README and download site install
steps now describe the assistant (PR #40).

New installs open the setup assistant: pick a language, then **Set Me Up**
downloads the speech model and, for English, the S1-mini cleanup model in the
background, asks for Microphone and Accessibility, sets right ⌥ (hold to talk)
and ends with a practice box. **Let me choose each step** walks the same steps
one at a time. Installs that already have settings never see it; it can be run
again from Home.

The packaging Mac's Xcode had updated to 27.3 (27C47), which the preflight did
not accept. It was measured with `validation/foundation-checks/run.sh` and
accepted in PR #41 before packaging.

## Published artifacts

| Field | Value |
| --- | --- |
| Source commit | `f795b68d7609e43a78de35d7d0351347bfe6bb3e` (tag `v0.5.0`) |
| Version / build | 0.5.0 / 12 |
| Architecture / updates | arm64 / sparkle (opt-in, off by default) |
| Toolchain | Xcode 27.3 (27C47), macOS SDK 27.3 |
| DMG | `Remy-0.5.0-arm64.dmg`, 24,190,529 bytes |
| DMG SHA256 | `20d51af9a2f88b6caac68aa0d57eca841a18873a4b115f9f309dbc355acd1136` |
| Update ZIP | `Remy-0.5.0-arm64.zip`, 24,919,760 bytes |
| ZIP SHA256 | `93ee752d7797cba436f01af76fc215ef5da2244b270c9a5f0bec74e507f34196` |
| Appcast SHA256 | `bdbd2daa04a0e9612c07ae8e3ea0841781bf15ce1812d3c75fe603c3628678d7` |
| Lockfile SHA256 | `4383bccd7fc32976e1c5dbdde45b5a47244a6b279584b444ebce13c21e03ea00` |
| Model manifest SHA256 | `cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d` |

## Release script gates

A first run stopped at the toolchain preflight (Xcode 27.3 not yet accepted)
before building anything. After PR #41, the run for build 12 passed every hard
gate:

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

After publication, the DMG and ZIP downloaded from the release matched the
SHA256 values above, and the tag resolved to the source commit. The downloaded
ZIP's EdDSA signature verified. `https://brysonjl.github.io/remy/appcast.xml`
served 0.5.0 (`gh-pages` 52580ae, pushed by the owner, byte-identical to the
candidate's appcast), and the download site's DMG link for 0.5.0 resolved to
the published DMG.

## Source checks

Full suite through `run.sh` on Xcode 27.3 at edca68a (the source commit adds
only the toolchain entry and its docs): 1317 tests, 0 failures (60 skipped),
with unsigned Debug and Release builds and the offline harness (49 tests). Hosted validation on the
source commit passed (Xcode 27.1 full validation and source/release-gate checks).
New tests cover the setup assistant and the Home page's tidy-up,
language-change and progress rules (`SetupAssistantTests`, `HomeTests`).

## Live checks

On the build Mac, with a signed Remy Dev build of the merged source:

- **New user.** Remy Dev's Microphone and Accessibility permissions were reset
  (`tccutil`), and its settings and data folder were set aside. It opened into
  the setup assistant; **Set Me Up** showed the real macOS microphone prompt,
  then the Accessibility hint. Remy noticed Accessibility being switched on
  without a restart. Parakeet v2 and S1-mini downloaded in the background, the
  key step defaulted to right ⌥, and Home ended **Ready to dictate**.
- **Existing installs.** Settings carried over from earlier versions do not
  show the assistant (covered by `SetupAssistantTests`). The owner's Mac then
  updated the published 0.4.3 in place to 0.5.0 through the update feed. It
  opened on Home, **Ready to dictate**, with no setup assistant, and kept its
  key (right ⌥, tap mode), speech model, remote cleanup server and custom words.
- **Home.** The tidy-up switch downloaded S1-mini and turned on; a language
  change whose download failed (models folder made read-only) rolled back to
  the previous language and model with **Try Again**, and Try Again then
  succeeded. A language change to a model without progress reporting showed
  "Finishing… this can take a few minutes" past 90% and ended Ready, with
  tidy-up already switched for the new language.

## Not covered

This is a narrower early-beta claim than the full
[binary beta gates](../../../docs/release-readiness.md#binary-beta-gates).
Not yet exercised: the published candidate on a clean macOS account or second
Mac (the new-user check above used Remy Dev on the build Mac's account), macOS
versions other than the build machine's, uninstall, the destination matrix, and
fault and soak testing.
