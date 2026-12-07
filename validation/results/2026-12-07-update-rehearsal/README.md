# Sparkle update rehearsal (0.2.90 → 0.2.91)

Run on 2026-12-07 for the N→N+1 rehearsal in the
[auto-update plan](../../../docs/engineering/auto-update-plan.md). Both
candidates were built from the key-file branch with the sparkle policy. They
were never released: 0.2.91's ZIP was attached to a temporary prerelease and
its appcast served from `gh-pages` for the rehearsal only. Both were deleted
afterwards (the feed URL and ZIP URL returned 404).

## Candidates

| Field | 0.2.90 (A) | 0.2.91 (B) |
| --- | --- | --- |
| Source commit | `e6abe09ab6a1d8d9aa2bd8f9c7a715a7a77731b4` (clean) | same |
| Version / build | 0.2.90 / 5 | 0.2.91 / 6 |
| Architecture / updates | arm64 / sparkle | arm64 / sparkle |
| DMG SHA256 | `8c4c56069dcb65f633a2227a0386c40c08b6af94a09db480ef68a1076707dc27` | `5b196fbb558c86c9d3b60ee4fab20dbe54f0ab8dcb47b9d10c3ded3cde93dff7` |
| ZIP SHA256 | `3a7a2618f4b6010723f10db34bff16e38cb5cfe9f22b9e6cca861ba638724466` | `5fe31f741602efcb3c3074e050c3d2f5f7431a9b3ea762e955a2480b7b016c70` |
| Appcast SHA256 | `2d058851769c81aa8e8c5cc9fd100416cbdce6e6e38522b471ef598ecd4ada63` | `8aab398cf90ab841780cc7a7979c7c94085a513a6ba6c06188a53cad8495c5b0` |

Toolchain: Xcode 27.2 (27B52), macOS SDK 27.2, on an Apple M4 Pro running
macOS 27.0.1. Lockfile SHA256
`8f72a9d408f6be83aa17962e0671f0322160407f83eacf990e8b464664cf52e1`; model
manifest SHA256
`cda0167b02368f3f2c54e4be8e850c6e8f85f40da3a57403f088d2425976002d`.

## Release script gates

All hard gates in `release-macos.sh` passed for both builds: clean tree,
toolchain and lock verification, trust injection, Developer ID signing,
sparkle-policy bundle checks (feed URL, 32-byte EdDSA key, Sparkle framework
and helpers signed by the same team with hardened runtime), app and DMG
notarization **Accepted**, stapled and validated, and Gatekeeper
`source=Notarized Developer ID`. The ZIP was made from the stapled app and its
extracted copy passed stapler, codesign, the verifier and Gatekeeper.
`sign_update --verify` accepted 0.2.90's ZIP signature, and the 0.2.91 ZIP
downloaded from the release URL matched its SHA256.

## Update results

| Check | Result |
| --- | --- |
| Install 0.2.90 from its DMG over 0.2.1 | No Microphone or Accessibility prompts; About showed "Check for Updates…"; automatic checks off. |
| Manual update 0.2.90 → 0.2.91 with the app running | Sparkle offered 0.2.91, installed it and relaunched without a manual quit. Same path in `~/Applications`, valid signature, no quarantine. |
| Permission continuity | No new TCC prompts; dictation and paste worked after relaunch. |
| Login item | "Launch at login" still on in Remy and listed in System Settings. |
| Data continuity | Of 75 files (1.56 GB) in Application Support, none added or removed. Only `History/history.sqlite` changed, from the test dictation. |
| User preference | Automatic checks stayed off across the update; in the scheduled test, on stayed on. |
| Downgrade | Appcast offering build 5 to build 6: "You're up to date"; nothing offered. |
| Signature mismatch | Build 7 entry pointing at the real ZIP with one signature byte flipped: "The update is improperly signed and could not be validated"; app unchanged. |
| Malformed feed | Truncated XML: "An error occurred while parsing the update feed"; nothing installed. |
| Scheduled find (gentle reminder) | With an overdue last-check time, turning on automatic checks found 0.2.91 with no window. Settings showed "Update available: 0.2.91"; Install… opened Sparkle's window and the update installed and relaunched. |

## Findings

- Sparkle's update window offers "Automatically download and install updates
  in the future". Ticking it would allow silent installs, contrary to the plan
  and the Settings caption. Fixed after the rehearsal on the same branch:
  `SUAllowsAutomaticUpdates` is false in Info.plist, which hides the option,
  and `check.py` and the release verifier require it. Confirm the option is
  gone in the update window during the first real Sparkle update.
- The release-notes pane renders the full GitHub release page. It works but is
  cramped; a plain release-notes page would read better.

## Not covered

The scheduled-check refusal while dictating was not exercised (unit tests
cover the decision only). Not run: unreachable feed, disk full during
extraction, a clean account or second Mac, macOS versions other than the build
machine's, and the status-menu "Update Available" title. Privacy claims about
the check request (User-Agent, no system profile) were not captured on the
wire.
