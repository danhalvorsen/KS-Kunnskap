using Platform.Security.Maskinporten.Abstractions;
using System.Text.Json;

namespace Platform.Security.Maskinporten.Authentication;

// Outbound sanity checks only. Signature/audience verification belongs to the receiving API.
internal static class MaskinportenTokenChecks
{
    public static void EnsureUsable(string token, string requestedScope, Uri issuer, DateTimeOffset now)
    {
        if (string.IsNullOrWhiteSpace(token))
            throw new MaskinportenTokenException("Maskinporten returned an empty access token.");
        try
        {
            var parts = token.Split('.');
            if (parts.Length != 3 || parts.Any(string.IsNullOrEmpty))
                throw Invalid();
            using var header = JsonDocument.Parse(Decode(parts[0]));
            using var payload = JsonDocument.Parse(Decode(parts[1]));
            if (!header.RootElement.TryGetProperty("alg", out var algorithm)
                || string.IsNullOrWhiteSpace(algorithm.GetString())
                || string.Equals(algorithm.GetString(), "none", StringComparison.OrdinalIgnoreCase))
                throw Invalid();
            var claims = payload.RootElement;
            if (!Uri.TryCreate(claims.GetProperty("iss").GetString(), UriKind.Absolute, out var actualIssuer)
                || actualIssuer != issuer
                || claims.GetProperty("exp").GetInt64() <= now.ToUnixTimeSeconds())
                throw Invalid();
            var granted = (claims.GetProperty("scope").GetString() ?? string.Empty)
                .Split(' ', StringSplitOptions.RemoveEmptyEntries).ToHashSet(StringComparer.Ordinal);
            if (!requestedScope.Split(' ', StringSplitOptions.RemoveEmptyEntries).All(granted.Contains))
                throw Invalid();
            if (claims.TryGetProperty("nbf", out var notBefore) && notBefore.GetInt64() > now.ToUnixTimeSeconds())
                throw Invalid();
        }
        catch (Exception error) when (error is JsonException or FormatException or InvalidOperationException or KeyNotFoundException or OverflowException)
        {
            throw Invalid();
        }
    }

    private static byte[] Decode(string value)
    {
        var normalized = value.Replace('-', '+').Replace('_', '/');
        return Convert.FromBase64String(normalized.PadRight((normalized.Length + 3) / 4 * 4, '='));
    }

    private static MaskinportenTokenException Invalid() =>
        new("Maskinporten access token has invalid format, issuer, validity period or scope.");
}
