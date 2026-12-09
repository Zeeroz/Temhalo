using System.Globalization;
using System.Net;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.RateLimiting;

namespace Temhalo.AccountBroker;

public static class Program
{
    public static Task Main(string[] args) => BrokerApplication.Build(args).RunAsync();
}

public sealed record BrokerOptions(string ClientId, string ClientSecret, int CallbackPort = 18473)
{
    public string RedirectUri => $"http://localhost:{CallbackPort}/oauth/callback";
    public void Validate()
    {
        if (string.IsNullOrWhiteSpace(ClientId) || string.IsNullOrWhiteSpace(ClientSecret) || CallbackPort is < 1024 or > 65535)
            throw new InvalidOperationException("Configurez Kick__ClientId, Kick__ClientSecret et un port de retour local valide sur le serveur.");
    }
    public override string ToString() => "Configuration du service Kick [secret masqué]";
}

/// <summary>No credentials in source, desktop binaries, logs, URLs or browser storage. Fixed upstream and callback.</summary>
public static class BrokerApplication
{
    public static WebApplication Build(string[] args, BrokerOptions? options = null, HttpMessageHandler? testHandler = null)
    {
        var builder = WebApplication.CreateSlimBuilder(args);
        builder.Logging.ClearProviders(); // Never log callback codes, forms or upstream bodies.
        options ??= new(builder.Configuration["Kick:ClientId"] ?? "", builder.Configuration["Kick:ClientSecret"] ?? "",
            int.TryParse(builder.Configuration["Kick:CallbackPort"], out int port) ? port : 18473);
        options.Validate();
        builder.WebHost.ConfigureKestrel(server => { server.AddServerHeader = false; server.Limits.MaxRequestBodySize = 32768; });
        bool trustForwardedHeaders = bool.TryParse(builder.Configuration["Broker:TrustForwardedHeaders"], out bool trust) && trust;
        if (trustForwardedHeaders)
        {
            builder.Services.Configure<ForwardedHeadersOptions>(forwarded =>
            {
                forwarded.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
                forwarded.ForwardLimit = 1;
                string proxies = builder.Configuration["Broker:KnownProxies"] ?? "";
                foreach (string raw in proxies.Split([',', ';', ' '], StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries))
                    if (IPAddress.TryParse(raw, out var ip)) forwarded.KnownProxies.Add(ip);
            });
        }
        builder.Services.AddRateLimiter(limits =>
        {
            limits.RejectionStatusCode = 429;
            limits.AddPolicy("oauth-token", context =>
                RateLimitPartition.GetFixedWindowLimiter(context.Connection.RemoteIpAddress?.ToString() ?? "unknown", _ => new FixedWindowRateLimiterOptions
                { PermitLimit = 30, Window = TimeSpan.FromMinutes(1), QueueLimit = 0, AutoReplenishment = true }));
        });
        var http = new HttpClient(testHandler ?? new SocketsHttpHandler
        {
            AllowAutoRedirect = false,
            PooledConnectionLifetime = TimeSpan.FromMinutes(2)
        }) { Timeout = TimeSpan.FromSeconds(20) };
        var app = builder.Build();
        app.Lifetime.ApplicationStopped.Register(http.Dispose);
        if (trustForwardedHeaders) app.UseForwardedHeaders();
        app.UseRateLimiter();
        app.MapGet("/health", (HttpContext context) =>
        {
            context.Response.Headers["X-Content-Type-Options"] = "nosniff";
            context.Response.Headers["X-Frame-Options"] = "DENY";
            return Results.Ok(new { service = "Temhalo account connection" });
        });
        app.MapPost("/oauth/token", async (HttpContext context) =>
        {
            context.Response.Headers.CacheControl = "no-store";
            context.Response.Headers.Pragma = "no-cache";
            context.Response.Headers["X-Content-Type-Options"] = "nosniff";
            context.Response.Headers["X-Frame-Options"] = "DENY";
            // Native app only: browsers cannot set this header cross-origin without a CORS preflight.
            if (context.Request.Headers.Origin.Count > 0 || context.Request.Headers["X-Temhalo-Client"] != "desktop" ||
                !context.Request.HasFormContentType) return Results.BadRequest(new { error = "invalid_request" });
            IFormCollection form;
            try { form = await context.Request.ReadFormAsync(context.RequestAborted); }
            catch (InvalidDataException) { return Results.BadRequest(new { error = "invalid_request" }); }
            if (form["client_id"] != options.ClientId || form["client_id"].Count != 1 || form["grant_type"].Count != 1)
                return Results.BadRequest(new { error = "invalid_request" });
            string grant = form["grant_type"].ToString();
            var fields = new Dictionary<string, string>
            { ["client_id"] = options.ClientId, ["client_secret"] = options.ClientSecret, ["grant_type"] = grant };
            if (grant == "authorization_code")
            {
                string verifier = form["code_verifier"].ToString(), code = form["code"].ToString();
                if (form["redirect_uri"] != options.RedirectUri || code.Length is < 1 or > 4096 || form["code"].Count != 1 ||
                    code.Any(char.IsControl) ||
                    !Regex.IsMatch(verifier, "^[A-Za-z0-9._~-]{43,128}$", RegexOptions.CultureInvariant, TimeSpan.FromSeconds(1)))
                    return Results.BadRequest(new { error = "invalid_request" });
                fields["redirect_uri"] = options.RedirectUri; fields["code"] = code; fields["code_verifier"] = verifier;
            }
            else if (grant == "refresh_token")
            {
                string refreshToken = form["refresh_token"].ToString();
                if (form["refresh_token"].Count != 1 || refreshToken.Length is < 1 or > 16384 || refreshToken.Any(char.IsControl))
                    return Results.BadRequest(new { error = "invalid_request" });
                fields["refresh_token"] = refreshToken;
            }
            else return Results.BadRequest(new { error = "unsupported_grant_type" });
            try
            {
                using var request = new HttpRequestMessage(HttpMethod.Post, "https://id.kick.com/oauth/token") { Content = new FormUrlEncodedContent(fields) };
                using var response = await http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, context.RequestAborted);
                if (!response.IsSuccessStatusCode)
                {
                    int statusCode = response.StatusCode switch
                    {
                        HttpStatusCode.TooManyRequests => 429,
                        HttpStatusCode.BadRequest or HttpStatusCode.Unauthorized or HttpStatusCode.Forbidden => 400,
                        HttpStatusCode.ServiceUnavailable => 503,
                        _ => (int)response.StatusCode >= 500 ? 502 : 400
                    };
                    string errorCode = response.StatusCode is HttpStatusCode.BadRequest or HttpStatusCode.Unauthorized ? "invalid_grant" : "temporarily_unavailable";
                    return Results.Json(new { error = errorCode }, statusCode: statusCode);
                }
                if (response.Content.Headers.ContentLength > 65536) return Results.StatusCode(502);
                await using var stream = await response.Content.ReadAsStreamAsync(context.RequestAborted);
                using var bytes = new MemoryStream(); byte[] buffer = new byte[4096]; int read;
                while ((read = await stream.ReadAsync(buffer, context.RequestAborted)) > 0)
                { if (bytes.Length + read > 65536) return Results.StatusCode(502); bytes.Write(buffer, 0, read); }
                using var json = JsonDocument.Parse(bytes.ToArray());
                var root = json.RootElement;
                if (!root.TryGetProperty("access_token", out var accessProp) || accessProp.ValueKind != JsonValueKind.String ||
                    !root.TryGetProperty("expires_in", out var expiresProp) ||
                    !(expiresProp.ValueKind == JsonValueKind.Number && expiresProp.TryGetInt32(out int expiresIn) ||
                      expiresProp.ValueKind == JsonValueKind.String && int.TryParse(expiresProp.GetString(), NumberStyles.Integer, CultureInfo.InvariantCulture, out expiresIn)))
                    return Results.Json(new { error = "temporarily_unavailable" }, statusCode: 502);
                return Results.Json(new
                {
                    access_token = accessProp.GetString(),
                    refresh_token = root.TryGetProperty("refresh_token", out var refresh) && refresh.ValueKind == JsonValueKind.String ? refresh.GetString() : "",
                    token_type = "bearer", expires_in = expiresIn
                });
            }
            catch (OperationCanceledException) when (!context.RequestAborted.IsCancellationRequested) { return Results.StatusCode(504); }
            catch (Exception ex) when (ex is HttpRequestException or JsonException or InvalidOperationException or KeyNotFoundException or FormatException or OverflowException)
            { return Results.Json(new { error = "temporarily_unavailable" }, statusCode: 502); }
        }).RequireRateLimiting("oauth-token").DisableAntiforgery();
        return app;
    }
}
