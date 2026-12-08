# Release Notes For Agents

- The DMG is the primary public release artifact for this project.
- If asked to publish or cut a release, do not publish anything unless the DMG has been notarized, stapled, and validated successfully.
- Always use `./scripts/release-macos.sh` for release packaging unless the user explicitly asks for a different flow.
- The `.zip` is the Sparkle update archive and is produced only in Sparkle mode (when `app/Config/sparkle-public-ed-key.txt` is committed), from the stapled app, alongside a signed `appcast.xml`. Manual mode produces the DMG only. Publishing the appcast needs the owner's review; never upload or publish it yourself.
- Do not upload or publish a `.pkg` unless it has been separately signed, notarized, and verified.
- If DMG notarization, stapling, or validation fails, stop and do not publish the release.
- A release is not finished until the "After publishing" checklist in `RELEASE.md` is done: the download site (`site/`, served at https://brysonjl.github.io/remy/) must show the new version, and its copy must match the release. For Windows releases, use the Release checklist in `windows/README.md`. Track the checklist as tasks and report any unticked item to the owner.
