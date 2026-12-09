using System.Text.RegularExpressions;

namespace Temhalo.Infrastructure.Windows.Logging;

public static partial class NativeLogSanitizer
{
    // All native diagnostics cross this boundary. Never log process argument lists.
    public static string Sanitize(string value)
    {
        string clean = StreamUrl().Replace(value, "[stream-url]");
        clean = AuthScheme().Replace(clean, "$1 [redacted]");
        clean = Credential().Replace(clean, "$1$2=[redacted]");
        clean = clean.Replace("\r\n", " ").Replace('\r', ' ').Replace('\n', ' ');
        return clean.Length <= 4096 ? clean : clean[..4096] + "…";
    }

    [GeneratedRegex(@"(?i)\b(?:rtmps?|https?|srt)://[^\s\""'<>]+")]
    private static partial Regex StreamUrl();

    [GeneratedRegex(@"(?i)\b(Bearer|OAuth)\s+[^\s\""',;}\]]+")]
    private static partial Regex AuthScheme();

    [GeneratedRegex(@"(?i)(^|[\s\""'&?,;{])((?:access_|refresh_|id_|auth_)?token|(?:client_)?secret|stream_?key|password|code_verifier|device_code)\s*[\""']?\s*[=:]\s*[\""']?[^\s\""',;}\]]+")]
    private static partial Regex Credential();
}
