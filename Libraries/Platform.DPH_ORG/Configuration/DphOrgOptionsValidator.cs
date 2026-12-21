using FluentValidation;

namespace Platform.DPH_ORG.Configuration;

public sealed class DphOrgOptionsValidator : AbstractValidator<DphOrgOptions>
{
    public DphOrgOptionsValidator()
    {
        RuleFor(options => options.ConnectionString)
            .NotEmpty()
            .WithMessage("DPH_ORG connection string is required.");
    }
}
