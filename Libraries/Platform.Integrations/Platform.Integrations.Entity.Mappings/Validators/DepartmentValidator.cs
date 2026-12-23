using FluentValidation;
using KS_DomainModel.DphOrg;

namespace Platform.Integrations.Entity.Mappings.Validators;

public sealed class DepartmentValidator : AbstractValidator<Department>
{
    public DepartmentValidator()
    {
        RuleFor(x => x.OrganizationCode)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");

        RuleFor(x => x.DepartmentCode)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");

        RuleFor(x => x.Name)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");
    }
}
