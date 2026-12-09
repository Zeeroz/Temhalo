namespace Temhalo.Infrastructure.Windows.Logging;

/// <summary>Remember secrets only in RAM, before validation can produce a diagnostic.</summary>
public sealed class SecretRedactor
{
    private const int MaximumEntries = 128;
    private const int MinimumSecretLength = 4;
    public static SecretRedactor Shared { get; } = new();
    private string[] _values = [];

    public void Remember(string? value)
    {
        if (string.IsNullOrEmpty(value) || value.Length < MinimumSecretLength) return;
        RememberExact(value);
        string escaped = Uri.EscapeDataString(value);
        if (!string.Equals(escaped, value, StringComparison.Ordinal)) RememberExact(escaped);
    }

    private void RememberExact(string value)
    {
        string[] observed;
        string[] next;
        do
        {
            observed = Volatile.Read(ref _values);
            if (observed.Contains(value, StringComparer.Ordinal)) return;
            next = observed.Length >= MaximumEntries
                ? [.. observed.AsSpan(observed.Length - MaximumEntries + 1), value]
                : [.. observed, value];
        } while (Interlocked.CompareExchange(ref _values, next, observed) != observed);
    }

    public string Redact(string value)
    {
        foreach (string secret in Volatile.Read(ref _values)) value = value.Replace(secret, "[redacted]", StringComparison.Ordinal);
        return NativeLogSanitizer.Sanitize(value);
    }
}
