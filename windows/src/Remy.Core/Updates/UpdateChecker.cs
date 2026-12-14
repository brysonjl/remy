using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace Remy.Core.Updates;

/// <summary>A newer Windows release: its version and the GitHub release page to open.</summary>
public sealed record UpdateRelease(Version Version, Uri PageUrl);

public enum UpdateCheckStatus { UpToDate, Available, Failed }

public sealed record UpdateCheckResult(UpdateCheckStatus Status, UpdateRelease? Release = null);

/// <summary>
/// Manual "Check for Updates…" (settings-models.md: Sparkle is Mac-only). One HTTPS request to the
/// GitHub releases list, only when the user asks; it never downloads or installs anything.
/// Every Remy release is a prerelease, so releases/latest would skip them: list them and pick the
/// highest <c>windows-v&lt;version&gt;</c> tag instead.
/// </summary>
public sealed class UpdateChecker
{
    public const string ReleasesUrl = "https://api.github.com/repos/brysonjl/remy/releases?per_page=100";
    public const string TagPrefix = "windows-v";
    public const string ReleasePagePrefix = "https://github.com/brysonjl/remy/releases/tag/";
    public const int MaxResponseBytes = 2_097_152;

    private readonly HttpClient _client;

    /// <param name="handler">Optional handler (tests). When null a SocketsHttpHandler is created.</param>
    public UpdateChecker(HttpMessageHandler? handler = null)
    {
        handler ??= new SocketsHttpHandler
        {
            AllowAutoRedirect = false,
            UseCookies = false,
            AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate,
            ConnectTimeout = TimeSpan.FromSeconds(10),
        };
        _client = new HttpClient(handler, disposeHandler: true) { Timeout = TimeSpan.FromSeconds(20) };
    }

    public async Task<UpdateCheckResult> CheckAsync(Version current, CancellationToken ct = default)
    {
        try
        {
            using var request = new HttpRequestMessage(HttpMethod.Get, ReleasesUrl);
            request.Headers.UserAgent.Add(new ProductInfoHeaderValue("Remy-Windows", Format(current)));
            request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
            using var response = await _client.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, ct).ConfigureAwait(false);
            if (response.StatusCode != HttpStatusCode.OK) return new(UpdateCheckStatus.Failed);
            if (response.Content.Headers.ContentLength is > MaxResponseBytes) return new(UpdateCheckStatus.Failed);

            await using var stream = await response.Content.ReadAsStreamAsync(ct).ConfigureAwait(false);
            using var buffer = new MemoryStream();
            var chunk = new byte[81920];
            int read;
            while ((read = await stream.ReadAsync(chunk, ct).ConfigureAwait(false)) > 0)
            {
                if (buffer.Length + read > MaxResponseBytes) return new(UpdateCheckStatus.Failed);
                buffer.Write(chunk, 0, read);
            }
            return Evaluate(current, FindLatest(buffer.ToArray()));
        }
        catch (Exception e) when (e is HttpRequestException or TaskCanceledException or JsonException)
        {
            if (ct.IsCancellationRequested) throw;
            return new(UpdateCheckStatus.Failed);
        }
    }

    public static UpdateCheckResult Evaluate(Version current, UpdateRelease? latest) =>
        latest is not null && latest.Version > Normalize(current)
            ? new(UpdateCheckStatus.Available, latest)
            : new(UpdateCheckStatus.UpToDate);

    /// <summary>The highest published Windows release in a GitHub releases list, or null when there is none.</summary>
    public static UpdateRelease? FindLatest(byte[] json)
    {
        using var doc = JsonDocument.Parse(json);
        if (doc.RootElement.ValueKind != JsonValueKind.Array) throw new JsonException("Expected a list of releases.");

        UpdateRelease? best = null;
        foreach (var r in doc.RootElement.EnumerateArray())
        {
            if (r.ValueKind != JsonValueKind.Object) continue;
            if (r.TryGetProperty("draft", out var draft) && draft.ValueKind == JsonValueKind.True) continue;
            if (!r.TryGetProperty("tag_name", out var tagEl) || tagEl.GetString() is not { } tag) continue;
            if (!tag.StartsWith(TagPrefix, StringComparison.Ordinal)) continue;
            if (!Version.TryParse(tag[TagPrefix.Length..], out var version)) continue;
            // Open only this repository's release page for that tag, never a URL taken from elsewhere.
            if (!r.TryGetProperty("html_url", out var urlEl) || urlEl.GetString() is not { } url) continue;
            if (!string.Equals(url, ReleasePagePrefix + tag, StringComparison.Ordinal)) continue;

            version = Normalize(version);
            if (best is null || version > best.Version) best = new(version, new Uri(url));
        }
        return best;
    }

    /// <summary>Treat 0.2 and 0.2.0 as equal: missing parts count as zero.</summary>
    public static Version Normalize(Version v) => new(v.Major, Math.Max(v.Minor, 0), Math.Max(v.Build, 0));

    public static string Format(Version v) => Normalize(v).ToString(3);
}
