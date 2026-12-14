using System.Net;
using System.Text;
using Remy.Core.Updates;
using Xunit;

namespace Remy.Core.Tests.Updates;

public sealed class UpdateCheckerTests
{
    sealed class StubHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public List<HttpRequestMessage> Requests { get; } = [];
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
        {
            Requests.Add(request);
            return Task.FromResult(respond(request));
        }
    }

    static string Release(string tag, bool draft = false, string? url = null) =>
        $$"""{"tag_name":"{{tag}}","draft":{{(draft ? "true" : "false")}},"prerelease":true,"html_url":"{{url ?? UpdateChecker.ReleasePagePrefix + tag}}"}""";

    static byte[] List(params string[] releases) => Encoding.UTF8.GetBytes("[" + string.Join(",", releases) + "]");

    static HttpResponseMessage Ok(byte[] body) => new(HttpStatusCode.OK) { Content = new ByteArrayContent(body) };

    [Fact]
    public void FindLatest_picks_the_highest_windows_tag_and_ignores_mac_tags()
    {
        var latest = UpdateChecker.FindLatest(List(
            Release("v0.4.2"), Release("windows-v0.2.0"), Release("v0.4.1"), Release("windows-v0.10.0"), Release("windows-v0.1.0")));

        Assert.NotNull(latest);
        Assert.Equal(new Version(0, 10, 0), latest.Version);
        Assert.Equal("https://github.com/brysonjl/remy/releases/tag/windows-v0.10.0", latest.PageUrl.ToString());
    }

    [Fact]
    public void FindLatest_skips_drafts_unparsable_tags_and_foreign_urls()
    {
        var latest = UpdateChecker.FindLatest(List(
            Release("windows-v0.9.0", draft: true),
            Release("windows-vnext"),
            Release("windows-v0.8.0", url: "https://example.com/remy.zip"),
            Release("windows-v0.3.0")));

        Assert.Equal(new Version(0, 3, 0), latest!.Version);
    }

    [Fact]
    public void FindLatest_returns_null_without_windows_releases()
    {
        Assert.Null(UpdateChecker.FindLatest(List(Release("v0.4.2"))));
        Assert.Null(UpdateChecker.FindLatest(List()));
    }

    [Theory]
    [InlineData("0.2.0", "0.2.0", UpdateCheckStatus.UpToDate)]
    [InlineData("0.2", "0.2.0", UpdateCheckStatus.UpToDate)]
    [InlineData("0.3.0", "0.2.0", UpdateCheckStatus.UpToDate)]
    [InlineData("0.1.0", "0.2.0", UpdateCheckStatus.Available)]
    [InlineData("0.2.0", "0.2.1", UpdateCheckStatus.Available)]
    public void Evaluate_compares_versions(string current, string latest, UpdateCheckStatus expected)
    {
        var release = new UpdateRelease(Version.Parse(latest), new Uri(UpdateChecker.ReleasePagePrefix + "windows-v" + latest));
        Assert.Equal(expected, UpdateChecker.Evaluate(Version.Parse(current), release).Status);
    }

    [Fact]
    public async Task CheckAsync_reports_an_available_update_and_sends_one_identified_request()
    {
        var handler = new StubHandler(_ => Ok(List(Release("windows-v0.1.0"), Release("windows-v0.2.0"))));
        var result = await new UpdateChecker(handler).CheckAsync(new Version(0, 1, 0));

        Assert.Equal(UpdateCheckStatus.Available, result.Status);
        Assert.Equal(new Version(0, 2, 0), result.Release!.Version);
        var request = Assert.Single(handler.Requests);
        Assert.Equal(UpdateChecker.ReleasesUrl, request.RequestUri!.ToString());
        Assert.Equal("Remy-Windows/0.1.0", request.Headers.UserAgent.ToString());
    }

    [Fact]
    public async Task CheckAsync_fails_on_error_status_bad_json_or_network_error()
    {
        var notFound = await new UpdateChecker(new StubHandler(_ => new HttpResponseMessage(HttpStatusCode.Forbidden))).CheckAsync(new Version(0, 1, 0));
        var badJson = await new UpdateChecker(new StubHandler(_ => Ok(Encoding.UTF8.GetBytes("{\"message\":\"x\"}")))).CheckAsync(new Version(0, 1, 0));
        var offline = await new UpdateChecker(new StubHandler(_ => throw new HttpRequestException("offline"))).CheckAsync(new Version(0, 1, 0));

        Assert.Equal(UpdateCheckStatus.Failed, notFound.Status);
        Assert.Equal(UpdateCheckStatus.Failed, badJson.Status);
        Assert.Equal(UpdateCheckStatus.Failed, offline.Status);
    }

    [Fact]
    public async Task CheckAsync_fails_when_the_response_is_too_large()
    {
        var big = new byte[UpdateChecker.MaxResponseBytes + 1];
        var result = await new UpdateChecker(new StubHandler(_ => Ok(big))).CheckAsync(new Version(0, 1, 0));
        Assert.Equal(UpdateCheckStatus.Failed, result.Status);
    }
}
