# Download site

The source of [brysonjl.github.io/remy](https://brysonjl.github.io/remy/): a single
page with the download button, install steps and links into the docs. A second page,
[`/download/`](https://brysonjl.github.io/remy/download/), sends visitors straight
to the latest Mac DMG, so it works as a permanent link.

GitHub Pages serves the `gh-pages` branch, which also holds the Sparkle feed
`appcast.xml`. Both pages read the version from that feed (`assets/latest.js`) and
link to `releases/download/v<version>/Remy-<version>-arm64.dmg`. Publishing a
release's appcast is therefore all it takes to update the site; nothing here
changes per Mac release. If the feed can't be read, the button links to the releases
page.

The Windows preview has no feed, so its download link, version and size are written
into the `#windows` section of `index.html`; update them with each Windows release
and publish. Visitors on Windows see that download as the main button.

## Preview

```sh
mkdir -p /tmp/remy-preview/remy
cp -R site/. /tmp/remy-preview/remy/
curl -so /tmp/remy-preview/remy/appcast.xml https://brysonjl.github.io/remy/appcast.xml
python3 -m http.server -d /tmp/remy-preview -b 127.0.0.1 8000
```

Open `http://127.0.0.1:8000/remy/`. Without the `appcast.xml` copy, the button
falls back to the releases page.

## Publish

Only when the site itself changes, after its PR merges, and with the owner's OK.
This copies the committed files from `main` onto `gh-pages`, leaving
`appcast.xml` and `.nojekyll` alone:

```sh
git fetch origin main gh-pages
git worktree add -B gh-pages .local/gh-pages origin/gh-pages
git archive origin/main site ':!site/README.md' | tar -x --strip-components=1 -C .local/gh-pages
git -C .local/gh-pages status --short   # appcast.xml must not be listed
git -C .local/gh-pages add -A && git -C .local/gh-pages commit -m "Update the download site"
git -C .local/gh-pages push origin gh-pages
git worktree remove .local/gh-pages
```

To remove a file from the site, also delete it from `gh-pages` by hand.

Releases: see the "After publishing" checklist in [app/RELEASE.md](../app/RELEASE.md#after-publishing)
and the Release checklist in [windows/README.md](../windows/README.md#release).
