using System.Collections.Concurrent;

namespace MaskinPortalen.Tests.TestApi.Departments;

public static class KsDepartmentEndpoints
{
    private static class KsRequestHeaders
    {
        public const string IntegrationId = "IntegrasjonId";
        public const string IntegrationPassword = "IntegrasjonPassord";
    }
    public static WebApplication MapKsDepartmentEndpoints(this WebApplication app)
    {
        const string departments = "/kskunnskap-synkronisering/api/v1/organisasjon/{fiksOrgId:guid}/avdelinger";

        app.MapPost($"{departments}/full-synk", CaptureAsync);
        app.MapPost($"{departments}/legg-til-nye-avdelinger", CaptureAsync);
        app.MapPost($"{departments}/endre-avdelinger", CaptureAsync);
        app.MapPost($"{departments}/slett-avdelinger", CaptureAsync);

        return app;
    }

    private static async Task<IResult> CaptureAsync(HttpContext context, KsRequestCapture capture)
    {
        using var reader = new StreamReader(context.Request.Body);
        var body = await reader.ReadToEndAsync(context.RequestAborted);
        capture.Requests.Enqueue(new CapturedKsRequest(
            context.Request.Method,
            context.Request.Path.Value!,
            context.Request.Headers.Authorization.ToString(),
            context.Request.Headers[KsRequestHeaders.IntegrationId].ToString(),
            context.Request.Headers[KsRequestHeaders.IntegrationPassword].ToString(),
            context.Request.ContentType,
            body));

        return Results.Json(new { antallAkseptert = 1, antallFeil = 0 }, statusCode: StatusCodes.Status202Accepted);
    }
}

public sealed class KsRequestCapture
{
    public ConcurrentQueue<CapturedKsRequest> Requests { get; } = new();
}

public sealed record CapturedKsRequest(
    string Method,
    string Path,
    string Authorization,
    string IntegrationId,
    string IntegrationPassword,
    string? ContentType,
    string Body);
