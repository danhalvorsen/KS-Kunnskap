using Libraries.OpenAPI.Generated;
using Libraries.OpenAPI.Generated.Models;
using Microsoft.Extensions.Options;
using System.Text.Json;

namespace KS_Kunnskap.Tasks;

public sealed class StructureSyncTask(
    KsKunnskapApiClient client,
    IOptions<StructureSyncOptions> options) : ITask<SynkAvdelingerRespons?>
{
    private static readonly JsonSerializerOptions SerializerOptions = new(JsonSerializerDefaults.Web);
    private readonly StructureSyncOptions _options = options.Value;

    public Task<SynkAvdelingerRespons?> RunAsync(CancellationToken cancellationToken = default)
    {
        return _options.Operation switch
        {
            DepartmentSyncOperation.FullSync => RunFullSyncAsync(cancellationToken),
            DepartmentSyncOperation.Add => RunAddAsync(cancellationToken),
            DepartmentSyncOperation.Update => RunUpdateAsync(cancellationToken),
            DepartmentSyncOperation.Delete => RunDeleteAsync(cancellationToken),
            _ => throw new InvalidOperationException(
                $"Unsupported department synchronization operation '{_options.Operation}'.")
        };
    }

    private async Task<SynkAvdelingerRespons?> RunFullSyncAsync(CancellationToken cancellationToken)
    {
        var request = await ReadRequestAsync<FullSynkAvdelingerRequest>(cancellationToken);
        return await GetDepartments().FullSynk.PostAsync(request, cancellationToken: cancellationToken);
    }

    private async Task<SynkAvdelingerRespons?> RunAddAsync(CancellationToken cancellationToken)
    {
        var request = await ReadRequestAsync<LeggTilAvdelingerRequest>(cancellationToken);
        return await GetDepartments().LeggTilNyeAvdelinger.PostAsync(request, cancellationToken: cancellationToken);
    }

    private async Task<SynkAvdelingerRespons?> RunUpdateAsync(CancellationToken cancellationToken)
    {
        var request = await ReadRequestAsync<EndreAvdelingerRequest>(cancellationToken);
        return await GetDepartments().EndreAvdelinger.PostAsync(request, cancellationToken: cancellationToken);
    }

    private async Task<SynkAvdelingerRespons?> RunDeleteAsync(CancellationToken cancellationToken)
    {
        var request = await ReadRequestAsync<SlettAvdelingerRequest>(cancellationToken);
        return await GetDepartments().SlettAvdelinger.PostAsync(request, cancellationToken: cancellationToken);
    }

    private Libraries.OpenAPI.Generated.KskunnskapSynkronisering.Api.V1.Organisasjon.Item.Avdelinger.AvdelingerRequestBuilder GetDepartments()
    {
        return client
            .KskunnskapSynkronisering
            .Api
            .V1
            .Organisasjon[_options.FiksOrgId]
            .Avdelinger;
    }

    private async Task<TRequest> ReadRequestAsync<TRequest>(CancellationToken cancellationToken)
        where TRequest : class
    {
        var path = Path.GetFullPath(_options.InputFilePath, AppContext.BaseDirectory);
        await using var stream = File.OpenRead(path);

        return await JsonSerializer.DeserializeAsync<TRequest>(
                stream,
                SerializerOptions,
                cancellationToken)
            ?? throw new InvalidDataException(
                $"The input file '{path}' does not contain a valid {typeof(TRequest).Name} payload.");
    }
}
