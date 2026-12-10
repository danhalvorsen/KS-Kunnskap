using FluentValidation;

namespace Platform.DataHub;

internal sealed class DataHubOrganizationOptionsValidator
    : AbstractValidator<DataHubOrganizationOptions>
{
    public DataHubOrganizationOptionsValidator()
    {
        RuleFor(options => options.OrganizationClient)
            .NotEmpty()
            .WithMessage("DataHub organization client is required.");

        RuleFor(options => options.EmploymentCompany)
            .NotEmpty()
            .WithMessage("DataHub employment company is required.");

        RuleFor(options => options.UserIdSource)
            .Must(value => Enum.TryParse<DataHubUserIdSource>(
                    value,
                    ignoreCase: true,
                    out var parsed)
                && Enum.IsDefined(parsed))
            .WithMessage("DataHub user ID source must be UserName or InternalId.");
    }
}
