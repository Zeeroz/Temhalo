using System.Net;
using System.Net.Sockets;
using System.Text;

namespace Temhalo.Infrastructure.Windows.Accounts;

/// <summary>One-shot loopback HTTP/1.1 receiver, listening before the browser opens. No ASP.NET Core dependency or request logging.</summary>
public sealed class LoopbackAuthorization : IAsyncDisposable
{
    private const int MaximumRequestHeaderBytes = 8192;
    private readonly List<TcpListener> _listeners;
    private readonly CancellationTokenSource _stop = new();
    private readonly TaskCompletionSource<string> _code = new(TaskCreationOptions.RunContinuationsAsynchronously);
    private readonly string _state;
    private readonly Task[] _acceptLoops;
    private int _disposed;
    public Uri RedirectUri { get; }

    private LoopbackAuthorization(List<TcpListener> listeners, Uri redirectUri, string state)
    {
        _listeners = listeners;
        RedirectUri = redirectUri;
        _state = state;
        _acceptLoops = listeners.Select(listener => Task.Run(() => AcceptLoopAsync(listener))).ToArray();
    }

    public static Task<LoopbackAuthorization> StartAsync(string state, int port, bool localhost, CancellationToken token)
    {
        token.ThrowIfCancellationRequested();
        var listeners = new List<TcpListener>(2);
        try
        {
            var ipv4 = new TcpListener(IPAddress.Loopback, port);
            ipv4.Server.ExclusiveAddressUse = true;
            ipv4.Start(4);
            listeners.Add(ipv4);
            int actualPort = ((IPEndPoint)ipv4.LocalEndpoint).Port;

            if (localhost && Socket.OSSupportsIPv6)
            {
                try
                {
                    var ipv6 = new TcpListener(IPAddress.IPv6Loopback, actualPort);
                    ipv6.Server.ExclusiveAddressUse = true;
                    ipv6.Start(4);
                    listeners.Add(ipv6);
                }
                catch (SocketException)
                {
                    // IPv6 loopback unavailable on this machine; IPv4 remains bound.
                }
            }

            var uri = new UriBuilder("http", localhost ? "localhost" : "127.0.0.1", actualPort, "/oauth/callback").Uri;
            return Task.FromResult(new LoopbackAuthorization(listeners, uri, state));
        }
        catch
        {
            foreach (var listener in listeners)
            {
                try { listener.Stop(); } catch (SocketException) { }
            }
            throw;
        }
    }

    private async Task AcceptLoopAsync(TcpListener listener)
    {
        try
        {
            while (!_stop.IsCancellationRequested && !_code.Task.IsCompleted)
            {
                using var client = await listener.AcceptTcpClientAsync(_stop.Token).ConfigureAwait(false);
                await HandleClientAsync(client).ConfigureAwait(false);
            }
        }
        catch (OperationCanceledException) { }
        catch (SocketException) { }
        catch (ObjectDisposedException) { }
    }

    private async Task HandleClientAsync(TcpClient client)
    {
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(_stop.Token);
        timeout.CancelAfter(TimeSpan.FromSeconds(5));
        try
        {
            await using var stream = client.GetStream();
            string? rawRequest = await ReadHeadersAsync(stream, timeout.Token).ConfigureAwait(false);
            if (rawRequest is null)
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Retour non reconnu. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            string[] lines = rawRequest.Split("\r\n", StringSplitOptions.None);
            if (lines.Length == 0)
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Retour non reconnu. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            string[] requestLine = lines[0].Split(' ');
            if (requestLine.Length != 3 || requestLine[0] != "GET" || !requestLine[2].StartsWith("HTTP/1.", StringComparison.Ordinal))
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Retour non reconnu. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            string? hostHeader = null;
            bool invalidHeaders = false;
            for (int i = 1; i < lines.Length; i++)
            {
                string line = lines[i];
                if (line.Length == 0) break;
                int colon = line.IndexOf(':');
                if (colon <= 0) { invalidHeaders = true; break; }
                string name = line[..colon].Trim();
                string value = line[(colon + 1)..].Trim();
                if (name.Equals("Host", StringComparison.OrdinalIgnoreCase))
                {
                    if (hostHeader is not null) { invalidHeaders = true; break; }
                    hostHeader = value;
                }
                else if (name.Equals("Content-Length", StringComparison.OrdinalIgnoreCase) && value != "0")
                {
                    invalidHeaders = true; break;
                }
                else if (name.Equals("Transfer-Encoding", StringComparison.OrdinalIgnoreCase))
                {
                    invalidHeaders = true; break;
                }
            }

            string expectedHost = $"{RedirectUri.Host}:{RedirectUri.Port}";
            string target = requestLine[1];
            int queryIndex = target.IndexOf('?');
            string path = queryIndex >= 0 ? target[..queryIndex] : target;
            string queryString = queryIndex >= 0 ? target[(queryIndex + 1)..] : "";

            if (invalidHeaders || hostHeader is null ||
                !string.Equals(hostHeader, expectedHost, StringComparison.OrdinalIgnoreCase) ||
                path != "/oauth/callback")
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Retour non reconnu. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            var query = ParseQuery(queryString);
            if (!query.TryGetValue("state", out var states) || states.Count != 1 || !OAuthProof.Matches(_state, states[0]))
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Retour non reconnu. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            if (query.ContainsKey("error"))
            {
                _code.TrySetException(new AccountConnectionException("Autorisation refusée ou annulée. Vous pouvez réessayer ou utiliser une clé manuellement."));
            }
            else if (query.TryGetValue("code", out var codes) && codes.Count == 1 && codes[0].Length is > 0 and <= 4096)
            {
                _code.TrySetResult(codes[0]);
            }
            else
            {
                await WriteResponseAsync(stream, 400, "Bad Request", "Code absent. Revenez dans Temhalo.", timeout.Token).ConfigureAwait(false);
                return;
            }

            await WriteResponseAsync(stream, 200, "OK", "Vous pouvez fermer cet onglet et revenir dans Temhalo.", timeout.Token).ConfigureAwait(false);
        }
        catch (Exception ex) when (ex is IOException or SocketException or OperationCanceledException or ObjectDisposedException)
        {
            // Ignore abrupt browser disconnects; keep listening until valid callback or cancellation.
        }
    }

    private static async Task<string?> ReadHeadersAsync(NetworkStream stream, CancellationToken token)
    {
        byte[] buffer = new byte[MaximumRequestHeaderBytes];
        int total = 0;
        while (total < buffer.Length)
        {
            int read = await stream.ReadAsync(buffer.AsMemory(total, buffer.Length - total), token).ConfigureAwait(false);
            if (read == 0) return null;
            total += read;
            int end = IndexOfHeaderEnd(buffer.AsSpan(0, total));
            if (end >= 0) return Encoding.ASCII.GetString(buffer, 0, end);
        }
        return null;
    }

    private static int IndexOfHeaderEnd(ReadOnlySpan<byte> span)
    {
        for (int i = 0; i <= span.Length - 4; i++)
            if (span[i] == '\r' && span[i + 1] == '\n' && span[i + 2] == '\r' && span[i + 3] == '\n')
                return i;
        return -1;
    }

    private static Dictionary<string, List<string>> ParseQuery(string query)
    {
        var result = new Dictionary<string, List<string>>(StringComparer.Ordinal);
        if (query.Length == 0) return result;
        foreach (string pair in query.Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            int equals = pair.IndexOf('=');
            string rawKey = equals >= 0 ? pair[..equals] : pair;
            string rawValue = equals >= 0 ? pair[(equals + 1)..] : "";
            string key = DecodeComponent(rawKey);
            string value = DecodeComponent(rawValue);
            if (!result.TryGetValue(key, out var list)) { list = []; result[key] = list; }
            list.Add(value);
        }
        return result;
    }

    private static string DecodeComponent(string raw)
    {
        try { return Uri.UnescapeDataString(raw.Replace('+', ' ')); }
        catch (UriFormatException) { return ""; }
    }

    private static async Task WriteResponseAsync(NetworkStream stream, int statusCode, string reason, string body, CancellationToken token)
    {
        byte[] payload = Encoding.UTF8.GetBytes(body);
        string headers =
            $"HTTP/1.1 {statusCode} {reason}\r\n" +
            "Content-Type: text/plain; charset=utf-8\r\n" +
            $"Content-Length: {payload.Length}\r\n" +
            "Cache-Control: no-store\r\n" +
            "Content-Security-Policy: default-src 'none'; frame-ancestors 'none'\r\n" +
            "Referrer-Policy: no-referrer\r\n" +
            "X-Content-Type-Options: nosniff\r\n" +
            "Connection: close\r\n\r\n";
        byte[] headerBytes = Encoding.ASCII.GetBytes(headers);
        await stream.WriteAsync(headerBytes, token).ConfigureAwait(false);
        await stream.WriteAsync(payload, token).ConfigureAwait(false);
        await stream.FlushAsync(token).ConfigureAwait(false);
    }

    public Task<string> WaitAsync(CancellationToken token) => _code.Task.WaitAsync(token);

    public async ValueTask DisposeAsync()
    {
        if (Interlocked.Exchange(ref _disposed, 1) != 0) return;
        try { await _stop.CancelAsync().ConfigureAwait(false); } catch (ObjectDisposedException) { }
        foreach (var listener in _listeners)
        {
            try { listener.Stop(); } catch (SocketException) { }
        }
        try { await Task.WhenAll(_acceptLoops).WaitAsync(TimeSpan.FromSeconds(3)).ConfigureAwait(false); }
        catch (TimeoutException) { }
        catch (OperationCanceledException) { }
        finally { _stop.Dispose(); }
    }
}
