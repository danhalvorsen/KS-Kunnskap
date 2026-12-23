namespace Platform.Security.Maskinporten.Abstractions;

public sealed class MaskinportenTokenException(string message) : Exception(message);
