# Auto-update plan

Status: implementation is merged. The signing key exists in the owner's
keychain and its public key is in `app/Config/sparkle-public-ed-key.txt` on
the key-file PR branch, where rehearsal candidates are built. The feed is not
published. Releases from main stay manual until that PR merges after a
passing rehearsal. This plan must stay consistent with
[app/RELEASE.md](../../app/RELEASE.md) and
[release readiness](../release-readiness.md).

## Goal

Users who opt in receive the latest released Remy version through Sparkle: an
in-app enable switch, a signed update feed, in-place bundle replacement and a
relaunch. It uses the already-pinned Sparkle 2.9.6 framework.

Non-goals for the first iteration:

- Intel updates and a second architecture channel.
- Fully silent background installs without user confirmation.
- Replacing manual DMG download/install, which remains a supported path and
  a release gate.
- Editing Sparkle, self-hosting anything beyond a static HTTPS feed, or
  shipping an update-channel server component.

## Current state

- The latest release is v0.2.1 (build 4). Releases are GitHub prereleases
  tagged `vX.Y.Z`. No released version contains a working updater, so
  existing users cannot update automatically to the first Sparkle-enabled
  release. They must install it manually from the DMG.
- Sparkle 2.9.6 is a locked package pin
  (`app/Dictate Anywhere.xcodeproj/project.pbxproj`, `E2SPARKLE003`). The
  Sparkle tools (`sign_update`) come from the pinned SPM artifact at
  `app/.build/SourcePackages/artifacts/sparkle/Sparkle/bin/`.
- `Info.plist` is a single source file. It sets `SUEnableAutomaticChecks` and
  `SUAutomaticallyUpdate` to `false` and has no `SUFeedURL` or
  `SUPublicEDKey`. `validation/foundation-checks/check.py` and
  `app/scripts/remy-local.sh` assert that the source and local plist have no
  feed or key. That does not change: the source plist stays unconfigured
  forever.
- The release script sets the `DISTRIBUTION_BUILD` compile condition in the
  archive step (`release-macos.template.sh`). Local and development builds do
  not set it.
- `release-macos.template.sh` builds arm64 with Developer ID, notarizes,
  staples and validates the app and the DMG, and re-signs the embedded
  Sparkle helpers. Its temporary notarization ZIP is created before stapling,
  so it is not a stapled ZIP, and it is deleted.
- `app/scripts/release-macos.sh` is the owner's ignored copy of the template.
  It must be re-copied after the template changes.
- The app is not sandboxed, so no Sparkle installer-launcher or XPC
  entitlements are needed.

## Decisions

| Decision | Choice | Rationale |
| --- | --- | --- |
| Framework | Sparkle (already pinned) | In-place swap preserves TCC permissions and bundle identity; EdDSA-signed feed; mature relaunch logic; already in the bundle. A hand-rolled updater re-implements the manual flow with new trust questions. |
| Channels | Stable only | One feed reduces appcast and testing surface; a prerelease channel can be added later without breaking the feed format. |
| Default state | Off; user opts in with a Settings toggle | `SUEnableAutomaticChecks` is set explicitly in Info.plist, so Sparkle does not show its "check automatically?" permission prompt. No network call happens until the user opts in or checks manually. |
| Install behavior | Prompt to install; not silent. `SUAllowsAutomaticUpdates` is false in Info.plist, which hides Sparkle's "automatically download and install" option. | The user stays in control of when the app restarts. The rehearsal found that option in Sparkle's update window. |
| Where the updater is enabled | Only when compiled with `DISTRIBUTION_BUILD` and the bundle's Info.plist has both `SUFeedURL` and `SUPublicEDKey` | Otherwise nothing from Sparkle is instantiated. Dev and local builds can never check. |
| Info.plist | Source plist stays unconfigured; the release script injects `SUFeedURL` and `SUPublicEDKey` into the archived app's plist before code signing, for distribution builds only | Keeps `check.py` and `remy-local.sh` unchanged. Only `verify-release-app.py` (new `manual\|sparkle` policy) and `release-macos.template.sh` change. |
| Trust mode switch | Committed file `app/Config/sparkle-public-ed-key.txt` (base64 Ed25519 public key) | Absent: releases stay manual exactly as today. Committing it through a reviewed PR is the explicit trust milestone that turns on the Sparkle policy for subsequent distribution builds. |
| Update archive | In sparkle mode, a separate `Remy-<ver>-arm64.zip` is created from the stapled app after notarization | The temporary notarization ZIP predates stapling and is not reused. |
| Appcast | One-item `appcast.xml` written by `app/scripts/make-appcast.py` into the candidate dir | `generate_appcast` is not used: it also builds deltas and keeps old items. Signing uses `sign_update` only. |
| Publishing | Separate owner-reviewed step | The release script never uploads. The appcast goes to GitHub Pages and the ZIP to the GitHub release by hand. |
| Feed host | GitHub Pages for the appcast, release assets for the ZIP | Static HTTPS, no new service, no credentials in CI. |
| Key custody | Private key only in the owner's login keychain on the packaging Mac | Never in CI or the repo. Packaging already happens locally with distribution credentials. |
| Scheduling | Sparkle's own scheduler (timer-based, default daily) | An `SPUUpdaterDelegate` hook refuses scheduled checks while dictation is not idle. User-initiated checks always run. |
| Presentation | Scheduled finds use Sparkle's gentle reminders: no window pops up. Settings, About and the status menu show "Update available" and the user opens it. Manual "Check for Updates…" uses Sparkle's standard UI. | Remy is a menu-bar (LSUIElement) app that pastes into the frontmost app. A Sparkle window appearing mid-dictation could steal focus and misdirect a paste. |
| Old-version handling | Never self-downgrade | Sparkle ignores a lower `sparkle:version`. Downgrades stay a manual rollback ([local installation](local-installation.md#roll-back-without-destroying-data)). |

## Design overview

```mermaid
flowchart LR
  subgraph maintainer["Maintainer (packaging Mac)"]
    b["release-macos.sh: archive, inject feed + key,<br/>sign, notarize, staple, validate"] --> zip["Remy-ver-arm64.zip from the stapled app,<br/>extracted copy verified"]
    zip --> sig["sign_update (EdDSA,<br/>login keychain key)"] --> ac["make-appcast.py: one-item appcast.xml<br/>in the candidate dir"]
  end
  subgraph host["Publishing (separate owner-reviewed step)"]
    ac --> pages["GitHub Pages: appcast.xml"]
    zip --> assets["GitHub release assets: ZIP + SHA256SUMS"]
  end
  subgraph client["User's Mac (opt-in)"]
    t1["Enable in Settings<br/>checks off by default"] --> t2["Scheduled check (idle only)<br/>or manual check"]
    t2 --> t3["HTTPS GET appcast"]
    t3 --> t4{"Newer sparkle:version<br/>and valid EdDSA signature?"}
    t4 -- "no" --> idle["Nothing to do"]
    t4 -- "yes" --> t5["Scheduled: 'Update available' in UI<br/>Manual: standard Sparkle window"]
    t5 --> t6["Download ZIP, verify signature,<br/>replace bundle, relaunch"]
  end
```

### 1. Trust infrastructure (first, hardest to redo)

- Run Sparkle's `generate_keys` once on the packaging Mac. The private
  EdDSA key stays in the owner's login keychain. Back it up per the owner's
  key-recovery policy; losing it means every existing install needs a
  manual reinstall.
- Commit the public key as `app/Config/sparkle-public-ed-key.txt`. This is
  the trust milestone and goes through a reviewed PR.
- The release script injects `SUPublicEDKey` from that file and `SUFeedURL`
  (`https://brysonjl.github.io/remy/appcast.xml`, HTTPS only) into the
  archived app's Info.plist before code signing.
- Add the threat model to [SECURITY.md](../../SECURITY.md) (an "Update
  signing" section): what the key protects, what a leak means, how users
  disable checks.

### 2. Release pipeline

- `release-macos.template.sh` reads the key file. Absent: manual policy, as
  today. Present: sparkle policy.
- In sparkle mode, after notarization and stapling, the script creates
  `Remy-<ver>-arm64.zip` from the stapled app and verifies the extracted
  copy: stapler validate, codesign verification, `verify-release-app.py`
  and `spctl`.
- It signs the ZIP with `sign_update` and runs `app/scripts/make-appcast.py`
  to write a one-item `appcast.xml` (`sparkle:version` is the build number,
  strictly increasing; `sparkle:shortVersionString`; `length`;
  `sparkle:edSignature`; `minimumSystemVersion`; the release-asset ZIP URL)
  into the candidate dir. It never uploads.
- `release.json` gains `update_policy`, `update_archive` and
  `appcast_sha256`. `SHA256SUMS` lists the DMG, the ZIP and the appcast.
- `verify-release-app.py` gains a `manual|sparkle` policy. `manual`
  requires no feed or key, as today. `sparkle` requires the exact HTTPS
  `SUFeedURL`, a `SUPublicEDKey` that decodes to a 32-byte Ed25519 key, and
  the Sparkle framework and helpers signed by the same team with hardened
  runtime. The release script injects the key file's contents verbatim, so
  the bundle key matches the committed file by construction. Stub-failure tests mirror
  `test_verify_release_app.py` and `release-gates_test.sh`.
- `check.py` and `remy-local.sh` do not change.
- If any of this ever runs on CI, the private key stays out of CI: CI can
  verify a signature, never create one.
- Publishing is a separate, owner-reviewed step: appcast to GitHub Pages,
  ZIP to the GitHub release. Pages source is an open question below.

### 3. App code

- `SoftwareUpdater.swift` wraps `SPUUpdater` with the standard user driver
  and a delegate. It is enabled only under `DISTRIBUTION_BUILD` with both
  plist keys present; otherwise nothing from Sparkle is instantiated and
  `unavailableReason` explains why.
- The updater starts in `applicationDidFinishLaunching`.
  `RemyMigrationBootstrap` runs earlier, in `RemyEntryPoint.main()` before
  the app delegate exists, so an update cannot race the Dev to Release
  migration. No deferred-update mechanism is needed.
- The `SPUUpdaterDelegate` hook refuses scheduled checks while dictation is
  not idle. Manual checks always run.
- Settings (General): "Check for updates automatically" (default off) and
  "Check for Updates…". Settings, About and the status menu show "Update
  available" after a scheduled find.
- Updates never touch user data (models, history, keys live in Application
  Support and Keychain, outside the bundle).

### 4. Sequencing

1. Implementation (merged).
2. Security review of this plan. Generate keys and write the custody note
   (keys generated and backed up).
3. Rehearsal (below), built from the key-file PR branch.
4. Merge the key file through a reviewed PR. This enables the sparkle policy.
5. First Sparkle-enabled release ships as a manual DMG install. Later
   releases reach opted-in users through the feed. The manual DMG path stays
   supported and is released alongside.

### 5. Validation plan (the dominant cost)

Per [app/RELEASE.md](../../app/RELEASE.md), enabling updates requires
independently owned trust, update/migration testing and review of foundation
policy. Required before enabling for real users:

- Rehearse N to N+1 where both are Sparkle-enabled notarized builds built as
  rehearsal candidates (for example 0.3.0 then 0.3.1). A 0.2.1 install
  cannot be the starting point: it has no updater. Publish the rehearsal
  feed, then update the N install in place with the app running: the swap
  succeeds, relaunch shows the new version, no new Microphone or
  Accessibility prompt. Test from `~/Applications/Remy.app` and from a
  dragged copy.
- Permission continuity after the swap: no new TCC prompts, login item still
  on or off as configured (also an open question below), shortcut and
  microphone ownership transition cleanly at relaunch.
- Data continuity: downloaded models, history DB, cleanup profiles, API
  keys, custom sounds and migration receipts untouched.
- Migration ordering: confirm on a real update that
  `RemyMigrationBootstrap` completes before the updater starts.
- Scheduling: a scheduled check is refused while dictating; a scheduled
  find shows "Update available" without opening a window or taking focus;
  a manual check shows the standard UI.
- Downgrade rejection: a feed item with a lower `sparkle:version` is
  ignored. Bad-signature rejection: a ZIP that does not match its
  `sparkle:edSignature` is not installed.
- Offline and error paths: feed unreachable, no install; malformed feed, no
  install; disk full during extraction, failure surfaced and the previous
  bundle intact.
- Privacy: capture a real check and confirm it sends only an HTTPS GET for
  the appcast with the IP address and a User-Agent naming the app, its
  version and Sparkle's version, and that system profiling is off.
- Fresh manual download of the same release still passes the existing DMG
  gates in [release readiness](../release-readiness.md).
- Record results with the
  [candidate record](../release-readiness.md#candidate-record) template in
  `validation/results/`, including the feed, signatures and digests used.

### 6. Risks

- Key loss or compromise is catastrophic (arbitrary code execution on
  opted-in Macs). It needs the custody policy, backup, and a
  rotation/reinstall procedure written before first publication.
- Feed host compromise (GitHub account or Pages): the EdDSA signature over
  the ZIP is the primary mitigation, so a manipulated feed pointing at
  modified bytes fails verification. What remains at risk is availability:
  items can be deleted (users keep their installed version), or an older
  still-signed item can be served, which Sparkle rejects as a downgrade. The
  feed URL is baked into the signed app. Protect the repository with branch
  protection and 2FA and record the feed path's protection status.
- Sparkle 2.9.6: check its security advisories at implementation time and
  re-review `docs/third-party/Sparkle/LICENSE` provenance whenever the pin
  moves.
- macOS 14 (deployment target): verify Sparkle 2.9.6 supports it for the
  standard user driver and its XPC services, which have only run as disabled
  code so far.
- Update checks that run on a timer: the idle-only hook is the only guard
  against a check landing during dictation, so test it.

## Open questions

- Prerelease channel naming, if added later: `beta` channel items in the
  same feed or a separate appcast file.
- Whether the login item survives the bundle swap. Sparkle keeps the bundle
  path, so it should; verify during the rehearsal.

Resolved: the appcast is served by GitHub Pages from a dedicated `gh-pages`
branch containing only `appcast.xml`, so main's publication-hygiene checks
are unaffected. Sparkle's standard UI already shows "you're up to date" for
manual checks, so no extra UI is needed.
