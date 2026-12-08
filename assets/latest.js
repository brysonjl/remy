// Reads the newest release from the Sparkle feed served next to this site.
// The release process publishes appcast.xml only after the DMG is live, so the
// feed is the single source of truth for "latest". Resolves to null on any failure.
(function () {
  const REPO = 'https://github.com/brysonjl/remy';
  const SPARKLE = 'http://www.andymatuschak.org/xml-namespaces/sparkle';

  window.remyLatest = async function (feedUrl) {
    try {
      const response = await fetch(feedUrl, { cache: 'no-cache' });
      if (!response.ok) return null;
      const feed = new DOMParser().parseFromString(await response.text(), 'application/xml');
      const item = feed.querySelector('item');
      const version = item?.getElementsByTagNameNS(SPARKLE, 'shortVersionString')[0]?.textContent.trim();
      if (!version || !/^\d+\.\d+\.\d+$/.test(version)) return null;
      const published = new Date(item.querySelector('pubDate')?.textContent ?? '');
      return {
        version,
        date: isNaN(published) ? null : published,
        dmg: `${REPO}/releases/download/v${version}/Remy-${version}-arm64.dmg`,
        notes: `${REPO}/releases/tag/v${version}`,
      };
    } catch {
      return null;
    }
  };
})();
