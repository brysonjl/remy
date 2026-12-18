# Remy release preparation

The initial binary release target is **Apple silicon (arm64), manual updates,
DMG installation**. Manual remains the default and the DMG remains the primary
artifact. Since 0.3.0 the public key file is committed, so release builds use
the opt-in Sparkle policy; see the
[auto-update plan](../docs/engineering/auto-update-plan.md). The first prerelease, 0.1.0, was published on 2026-11-07
([release record](../validation/results/2026-11-07-release-0.1.0/README.md)); 0.2.0 on 2026-11-09
([release record](../validation/results/2026-11-09-release-0.2.0/README.md)); 0.2.1 on 2026-11-16
([release record](../validation/results/2026-11-16-release-0.2.1/README.md)); 0.3.0 on
2026-12-07 ([release record](../validation/results/2026-12-07-release-0.3.0/README.md)); 0.4.0 on
2026-12-08 ([release record](../validation/results/2026-12-08-release-0.4.0/README.md)); 0.4.1 on
2026-12-14 ([release record](../validation/results/2026-12-14-release-0.4.1/README.md)); 0.4.2 the same day
([release record](../validation/results/2026-12-14-release-0.4.2/README.md)); 0.4.3 on 2026-12-15
([release record](../validation/results/2026-12-15-release-0.4.3/README.md)); the latest, 0.5.0, on 2026-12-18
([release record](../validation/results/2026-12-18-release-0.5.0/README.md)). Intel support is outside this first release scope. 0.3.0 is the first
release with a working updater; earlier versions must install it from the DMG. Existing development
versions (`2.12.16`, build `58`) are inherited metadata, not Remy's release history.

## Candidate prerequisites

Before a public beta, complete the root release-readiness ledger and the applicable
[acceptance gates](../docs/evaluation/acceptance.md). Record current source SHA,
ordinary-suite results, opt-in skips, live compatibility and fault coverage,
privacy checks, exact bundled third-party notice review, and tested hardware/OS.
A macOS 14 deployment target does not establish macOS 14 compatibility.

A maintainer must choose Remy's independent public version and build number.
Pass numeric `RELEASE_VERSION` (major.minor.patch) and `RELEASE_BUILD` to packaging;
mark the eventual GitHub release **prerelease** for a beta. These explicit overrides
avoid accidentally publishing the inherited version and do not change development
project metadata. Record the chosen version in the candidate notes and tag.

Use one verified arm64 pair: Xcode **27.1 (27A9275) / SDK 27.0**,
**27.2 (27B52) / SDK 27.2** or **27.3 (27C47) / SDK 27.3**. 27.2 passed the
local full ordinary suite and unsigned Release build on 2026-11-05, and 27.3 on
2026-12-18. Full hosted validation remains on
GitHub's `xcode-27` preview image with the exact 27.1 directory; a green hosted
run is still required. The image's listed 27.2 candidate 27B48 is not the measured
local 27B52 build and is not accepted by preflight. See [foundation checks](../validation/foundation-checks/README.md).

## Local packaging setup

Run these commands from `app/`. Install `create-dmg`, full Xcode, your own
**Developer ID Application** signing identity, and a Keychain notarization profile.
Apple Development signing used for local installs is not the distribution identity.
The template never creates/imports credentials or publishes an artifact.

```sh
brew install create-dmg
xcrun notarytool store-credentials "remy-notary"
cp scripts/release-macos.template.sh scripts/release-macos.sh
chmod +x scripts/release-macos.sh
```

Re-copy the template whenever it changes; the ignored copy does not update itself.

`release-macos.sh` is ignored by Git. Compare any existing local copy with the
committed template before each candidate. Set the following in your shell or
ignored local script, substituting values you own:

```sh
export NOTARY_PROFILE="remy-notary"
export TEAM_ID="YOURTEAMID"
export DEVELOPER_ID_APP="Developer ID Application: Your Name (YOURTEAMID)"
# Choose and review these; example values are not an assigned release version.
export RELEASE_VERSION="0.1.0"
export RELEASE_BUILD="1"
./scripts/release-macos.sh
```

The script requires a clean committed working tree and refuses to replace an
existing candidate output. It resolves/verifies locked package revisions and
binary-archive hashes, archives arm64 with distribution tracing disabled, packages
LICENSE/ATTRIBUTION/third-party notices inside the app, verifies the bundle identity
and the update policy (disabled updater in manual mode), signs, notarizes/staples/validates the app and DMG, then mounts
the DMG and checks its app signature, architecture and Gatekeeper assessment.
Both notary submissions must return JSON status **Accepted**, even when the tool
itself exits zero. Any failed hard gate aborts without promoting a candidate.

Completed outputs are under `dist/Remy-<version>-<build>-arm64/`:

- `Remy-<version>-arm64.dmg`: primary manual-install artifact.
- `SHA256SUMS`: digest of that exact DMG.
- `release.json`: source SHA, compiler/SDK, version/build, architecture, lock/model
  manifest digests, and DMG hash/size.
- `dependencies.json` and the two notarization response JSON files: verification
  evidence for maintainer review. Review identifiers before sharing these reports.

In the default manual policy, a temporary ZIP exists only for app notarization.
No update feed, Sparkle signing key, public ZIP or PKG is generated, and the
inherited Sparkle framework stays linked with its updater disabled.

### Sparkle policy (opt-in)

The script uses the sparkle policy only when `app/Config/sparkle-public-ed-key.txt`
(a base64 Ed25519 public key) exists. Committing that file through a reviewed PR is
the trust milestone; without it, releases are manual exactly as above. Source
Info.plist never carries a feed or key: for distribution builds the script injects
`SUFeedURL` and `SUPublicEDKey` into the archived app before code signing, and
`verify-release-app.py` checks them. A rehearsal must pass first (see the plan's
validation section).

In sparkle mode the candidate directory also contains:

- `Remy-<version>-arm64.zip`: made from the stapled app after notarization; the
  extracted copy is checked (stapler, codesign, verifier, spctl) and signed with
  Sparkle's `sign_update`.
- `appcast.xml`: a one-item feed written by `scripts/make-appcast.py`.
- `release.json` adds `update_policy`, `update_archive` and `appcast_sha256`;
  `SHA256SUMS` lists the DMG, ZIP and appcast.

The script never uploads. Publishing the appcast (GitHub Pages) and the ZIP
(GitHub release) is a separate, owner-reviewed step.

**Key custody:** the EdDSA private key lives only in the owner's login keychain on
the packaging Mac, never in CI or the repository. Keep a backup; losing the key
means existing installs must be reinstalled manually, and a compromised key allows
arbitrary code on opted-in Macs. See [SECURITY.md](../SECURITY.md).

## Verification and publication

The packaging implementation has stubbed failure tests and completed its first
real run for 0.1.0. Passing source CI or stub tests does not establish valid
signing, notarization, installation or user compatibility.

### First-run prompts on a new machine

- **Keychain:** the first signing step asks whether `codesign` may use the
  Developer ID key. Choose **Always Allow** promptly. Signing waits on the dialog,
  and a long wait fails the archive with "timestamps differ"; rerun after allowing.
- **Finder automation:** `create-dmg` scripts Finder to lay out the DMG window.
  Allow the terminal app to control Finder (System Settings → Privacy & Security →
  Automation), or the step times out with AppleEvent error -1712.
- **First notarization:** a new developer team's first submission can take 30
  minutes or more; later submissions usually finish in a few minutes.

A failed run deletes its partial candidate, so rerun the whole script. Reuse the
same version with a new build number when replacing an unpublished candidate.

Before publication, test the exact candidate as a fresh browser download on a clean
account/Mac: Gatekeeper/offline ticket behavior, first-launch permissions, model
installation, dictation, offline local operation, manual upgrade, history/schema
migration, rollback restrictions, permission continuity, uninstall and retained-data
instructions. Check every advertised OS/hardware combination. Keep a previous
working app/data backup for migration tests. Review complete native binary notices;
the inventory's unresolved transitive items are not legal clearance.

Publish only after these checks and owner release decisions are complete. Link the
exact source commit/tag and prerelease notes, attach the verified DMG and checksum,
and verify downloaded bytes match `SHA256SUMS`. Never expose an upstream appcast.
GitHub's `releases/latest` link skips prereleases, so don't link to it. Link to the
download site instead: `https://brysonjl.github.io/remy/` (or `/download/` for the
DMG itself). The site reads the version from the published `appcast.xml`, so
publishing the appcast is what moves it to the new release; a release without
an appcast leaves the site on the previous one. Its source and publishing steps
are in [`site/`](../site/README.md).
The script does not commit, tag, upload or publish.

Per [AGENTS.md](AGENTS.md), a DMG must be notarized, stapled and validated before
publication. If any check fails, stop release publication. A PKG would need its own
separate signing, notarization and verification process.

## After publishing

A release isn't finished when the GitHub release is up. Copy this list into the
release PR or issue and tick it off:

- [ ] **Appcast:** after the DMG and ZIP downloads verify, push the candidate's
  `appcast.xml` to `gh-pages` (owner-reviewed). This also moves the download site
  to the new version.
- [ ] **Site reference:** within about ten minutes, `https://brysonjl.github.io/remy/`
  shows the new version and date, and `https://brysonjl.github.io/remy/download/`
  downloads `Remy-<version>-arm64.dmg`.
- [ ] **Site copy:** read `site/index.html` against the release. Check the hero and
  demo claims, requirements (macOS version, Apple silicon), install steps and model
  sizes, the Updates card (which versions update in place) and the privacy rows.
  Fix anything stale in the docs PR.
- [ ] **Docs PR:** `CHANGELOG.md`, the release record
  `validation/results/<date>-release-<version>/README.md`, and version references
  in `README.md`, `SECURITY.md`, this file and `docs/release-readiness.md`.
- [ ] **Publish the site** after the docs PR merges, if it changed `site/`, using
  the steps in [site/README.md](../site/README.md#publish), with the owner's OK.

Windows preview releases have their own list in the
[Windows README](../windows/README.md#release).

## Safe local regression checks

From the repository root:

```sh
python3 validation/foundation-checks/check.py
bash -n app/scripts/release-macos.template.sh app/scripts/release-gates.sh
bash app/scripts/release-gates_test.sh
python3 -m unittest discover -s app/scripts -p 'test_*.py'
```

These tests use stub `xcrun` calls and never submit software or access credentials.
The old universal verifier is retained for historical/deferred Intel work; the
current release uses `verify-release-app.py` to require arm64 in all embedded code.
