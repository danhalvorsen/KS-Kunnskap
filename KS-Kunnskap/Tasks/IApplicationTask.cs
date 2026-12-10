namespace KS_Kunnskap.Tasks;

internal interface IApplicationTask
{
    Task<int> ExecuteAsync(CancellationToken cancellationToken);
}
