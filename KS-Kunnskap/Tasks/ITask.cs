namespace KS_Kunnskap.Tasks;

public interface ITask<TResult>
{
    Task<TResult> RunAsync(CancellationToken cancellationToken = default);
}
