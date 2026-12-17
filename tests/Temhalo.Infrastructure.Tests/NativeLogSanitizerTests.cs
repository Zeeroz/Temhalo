using Temhalo.Infrastructure.Windows.Logging;
using Xunit;

namespace Temhalo.Infrastructure.Tests;

public sealed class NativeLogSanitizerTests
{
    [Theory]
    [InlineData("Cannot open rtmps://ingest.example/app/private-key", "private-key")]
    [InlineData("HTTP error https://example.test/?token=abc123", "abc123")]
    [InlineData("stream_key=abc123 rejected", "abc123")]
    [InlineData("password:abc123", "abc123")]
    [InlineData("access_token=topsecret_acc refresh_token=topsecret_ref", "topsecret_acc")]
    [InlineData("access_token=topsecret_acc refresh_token=topsecret_ref", "topsecret_ref")]
    [InlineData("client_secret=supersecret123", "supersecret123")]
    [InlineData("{\"access_token\":\"json-secret-42\"}", "json-secret-42")]
    [InlineData("Authorization: Bearer jwt.token.value", "jwt.token.value")]
    [InlineData("Authorization: OAuth twitch.oauth.value", "twitch.oauth.value")]
    public void RemovesCredentialsBeforeLogging(string nativeMessage, string secret)
        => Assert.DoesNotContain(secret, NativeLogSanitizer.Sanitize(nativeMessage), StringComparison.Ordinal);

    [Fact]
    public void NeutralizesLineBreaksInSanitizedMessages()
        => Assert.Equal("line1 line2 line3", NativeLogSanitizer.Sanitize("line1\r\nline2\nline3"));

    [Fact]
    public void PublisherTrackerIgnoresShortMessagesWithoutThrowing()
    {
        var tracker = new Temhalo.Infrastructure.Windows.Processes.PublisherTracker();
        tracker.Observe("""{"message":""}""");
        tracker.Observe("""{"message":"EOF"}""");
        tracker.Observe("""{"message":"ready"}""");
        Assert.False(tracker.Connected);
        tracker.Observe("""{"message":"[RTMP] [conn 127.0.0.1:5000] is publishing to path 'live/stream'"}""");
        Assert.True(tracker.Connected);
        tracker.Observe("""{"message":"[RTMP] [conn 127.0.0.1:5000] closed: EOF"}""");
        Assert.False(tracker.Connected);
    }

    [Fact]
    public void RtmpsEmitterEnforcesTlsVerificationWhilePlainRtmpDoesNot()
    {
        string[] rtmps = Temhalo.Infrastructure.Windows.Processes.LocalRelaySupervisor.EmitterArguments("rtmps://ingest.example.test/live/key", network: true);
        string[] rtmp = Temhalo.Infrastructure.Windows.Processes.LocalRelaySupervisor.EmitterArguments("rtmp://ingest.example.test/live/key", network: true);
        Assert.Contains("-tls_verify", rtmps);
        Assert.DoesNotContain("-tls_verify", rtmp);
    }

    [Fact]
    public void KeepsUsefulErrors()
        => Assert.Equal("Broken pipe", NativeLogSanitizer.Sanitize("Broken pipe"));
}
