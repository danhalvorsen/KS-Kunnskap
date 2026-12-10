using FluentValidation;

namespace Platform.DataHub;

internal sealed class DataHubConnectionOptionsValidator
    : AbstractValidator<DataHubConnectionOptions>
{
    public DataHubConnectionOptionsValidator()
    {
        RuleFor(options => options.ConnectionString)
            .NotEmpty()
            .WithMessage("DataHub connection string is required.");
    }
}
