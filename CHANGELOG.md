# Changelog

Remy's version numbers start at 0.1.0. Historical Dictate Anywhere release notes
describe the upstream application.

## 0.5.0 — 2026-12-18 (early beta prerelease)

- **A setup assistant for new installs.** On first launch, **Set Me Up** picks
  a speech model for the chosen language, downloads it and, for English, the
  S1-mini cleanup model in the background, asks for Microphone and
  Accessibility, sets right ⌥ (hold to talk) and ends with a practice box.
  **Let me choose each step** walks the same steps one at a time. Installs with
  existing settings never see it (PR #37).
- **Home, with the rest under Advanced.** The window opens on Home: status, a
  box to try dictation, the dictation key, microphone, language, a **Tidy up my
  words** switch and custom words. Speech models, cleanup providers, prompts,
  shortcuts and per-app styles are grouped under **Advanced** (PR #38).
- **Language changes from Home.** Remy says what will change before you
  confirm, downloads in the background, switches tidy-up together with the
  language, and goes back to the previous language and model if the download
  fails (PRs #38, #39).
- **Plainer menu bar menu.** A status line and key hint, and clearer names such
  as **Copy Last Dictation**, **Insert Without Tidying** and **Add a Word…**
  (PR #38).
- **Honest download progress.** Speech models without real progress say
  "Finishing… this can take a few minutes" instead of sitting at 90% (PR #39).
- **Xcode 27.3 accepted for builds and releases** (PR #41).

See the [0.5.0 release record](validation/results/2026-12-18-release-0.5.0/README.md)
for the published artifact and checks.

## 0.4.3 — 2026-12-15 (early beta prerelease)

- **Nemotron models stay downloaded after a restart.** FluidAudio 0.18.6
  downloads `encoder_int8_v2.mlmodelc` (English streaming) and
  `encoder_v2.mlmodelc` (Multilingual, 560–2240 ms tiers) in place of the older
  encoders, but Remy's on-disk check still required the older files. After a
  relaunch, the English Nemotron presets and Multilingual Nemotron showed as not
  downloaded. Remy now accepts either encoder (PR #32, from @jellis206).
- **Keyed shortcuts need their exact modifiers.** A ⌘Space shortcut also fired
  on ⌃⌘Space or ⇧⌘Space, and a single-key shortcut fired with any modifier
  held. Keyed shortcuts now match modifiers exactly, as modifier-only shortcuts
  already did; key-up still ends a press if modifiers change before release
  (PR #33, from @jellis206).
- **No false cancel-shortcut conflict.** Settings no longer reports a conflict
  between keyed dictation and cancel shortcuts on the same key whose modifiers
  differ (PR #34).

See the [0.4.3 release record](validation/results/2026-12-15-release-0.4.3/README.md)
for the published artifact and checks.

## 0.4.2 — 2026-12-14 (early beta prerelease)

- **Shortcuts work from keyboard macros.** A shortcut recorded on a keyboard
  keeps which side's modifiers were pressed, such as left Control + left
  Command + M. Macro keys and automation tools that send the same keys without
  that left/right detail were ignored. Remy now accepts such a press when
  exactly one dictation or transform shortcut fits. Shortcuts that need both
  sides of a modifier, or that differ only by side, still need the real keys
  (PR #28, from @houllette).

See the [0.4.2 release record](validation/results/2026-12-14-release-0.4.2/README.md)
for the published artifact and checks.

## 0.4.1 — 2026-12-14 (early beta prerelease)

- **Parakeet v3 and Ultra stay installed.** After a relaunch, Remy could show
  these models as not downloaded while they were still on disk, because it
  looked in a different folder from the one FluidAudio downloads to. Clicking
  Download finished at once. Remy now uses FluidAudio's folder, so existing
  downloads are found without downloading again.
- **Deleting Parakeet v3 or Ultra frees the space.** Delete removed the wrong,
  empty folder and left about 500 MB on disk.

See the [0.4.1 release record](validation/results/2026-12-14-release-0.4.1/README.md)
for the published artifact and checks.

## 0.4.0 — 2026-12-08 (early beta prerelease)

- **Cohere Transcribe 2 Nano (beta).** A compact 450M-parameter multilingual
  model from Cohere, run on-device, under Speech Model → Alternatives. About
  500 MB; English, German, Dutch, Spanish, French, Italian, Portuguese, Polish,
  Greek and Chinese. Long dictation is split at pauses.
- **FluidAudio 0.18.6**, up from 0.17.5, with a repeated third-party notice
  review (NemoTextProcessing v0.3.4, new FluidAudio notices).
- **Cleanup model prepared once.** Changing the cleanup model while it was still
  loading could prepare the new one twice.

See the [0.4.0 release record](validation/results/2026-12-08-release-0.4.0/README.md)
for the published artifact and checks.

## 0.3.0 — 2026-12-07 (early beta prerelease)

- **Auto-paste into terminals.** Rex and other terminals now get pasted text
  instead of a copy-only result. Terminals are recognized from a built-in list
  or from their text area's "terminal" or "shell" label, and never receive
  multi-line text, so a pasted newline can't run a command.
- **Remy learns where you paste.** After a copy-only dictation, pressing ⌘V in
  the same app within 10 seconds offers to always paste there. Manage the list
  in Settings → General → Always paste into.
- **No System Events permission.** Pasting uses the app's Paste menu through
  Accessibility, then a ⌘V keystroke that follows your keyboard layout (Dvorak
  sends ⌘V, not ⌘K). The Apple Events entitlement is gone.
- **Opt-in in-app updates**, off by default. Updates are signed, need your
  approval, and a background find shows as "Update available" instead of a
  pop-up. This release installs from the DMG; later ones can arrive in place.

See the [0.3.0 release record](validation/results/2026-12-07-release-0.3.0/README.md)
for the published artifact and checks.

## 0.2.1 — 2026-11-16 (early beta prerelease)

- **ChatGPT dictation is no longer rewritten.** ChatGPT's empty message box
  exposes its placeholder text to other apps. Remy read it as a sentence you
  were in the middle of, so cleanup lowercased your first word, dropped your
  question mark and sometimes added words you never said. A box that only shows
  its placeholder now counts as empty, and spaces or blank lines around the
  cursor no longer count as text.
- **Cloud cleanup no longer sees text around a mid-sentence cursor.** Cloud
  providers get only the cursor position; Remy fixes the first word's
  capitalization and the end punctuation itself. Local models keep full context.
- "I'm", "I'll", "I'd" and "I've" stay capitalized when inserted mid-sentence.
- **App context sent:** each cleanup attempt in History shows the context the
  model received. The history database is backed up before its upgrade.

See the [0.2.1 release record](validation/results/2026-11-16-release-0.2.1/README.md)
for the published artifact and checks.

## 0.2.0 — 2026-11-09 (early beta prerelease)

- **Spelling corrections:** give a vocabulary term the spellings recognition
  produces for it ("heard as"), and Remy replaces them as whole words before
  cleanup, even with cleanup off.
- **Snippets:** say a trigger phrase to insert saved text such as a link,
  address or sign-off. Expansions are added after cleanup and never sent to a
  cleanup provider.
- **Vocabulary import:** add terms and heard-as spellings from a CSV file.
- **Custom writing styles:** edit the built-in styles' instructions and add your
  own, then choose them per kind of app.
- **Transforms:** select text in any app and press a shortcut to rewrite it with
  a saved prompt. Polish and Prompt Engineer are built in, and you can add up to
  eight of your own.
- **Spell names from the active window** (off by default): Remy reads the
  focused window's accessibility text to spell names you say the way they appear
  on screen. No screenshots, no new permission, and the names are never saved.
- Cleanup no longer inserts a vocabulary term or on-screen name in place of
  unrelated words; Remy restores what you said.

See the [0.2.0 release record](validation/results/2026-11-09-release-0.2.0/README.md)
for the published artifact and checks.

## 0.1.0 — 2026-11-07 (early beta prerelease)

First downloadable build: a notarized Apple silicon DMG with manual updates.

- Local Parakeet v2 speech recognition with revision-pinned, verified downloads.
- Optional local or remote cleanup, named profiles, vocabulary corrections and
  consent-controlled application context.
- Target-aware delivery, clipboard checks, manual recovery and visible cleanup
  fallback reasons.
- Isolated development/release storage, transcript history, interrupted-session
  recovery and explicit Dev-to-Release migration.
- Clear All includes recognized history rollback snapshots and recovery files,
  with an incomplete-deletion warning and explicit retry.
- Source contribution/security guidance, versioned third-party notices, privacy
  documentation and repeatable publication-hygiene checks.
- Apple silicon manual-update DMG preparation with fail-closed notarization,
  stapling, validation, bundle-policy and dependency-pin checks.
- Recording starts with the Purr sound and completes with Pop by default.

See the [0.1.0 release record](validation/results/2026-11-07-release-0.1.0/README.md)
for what was verified, and [release readiness](docs/release-readiness.md) for the
remaining beta gates.
