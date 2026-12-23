using FluentValidation;
using KS_DomainModel.DphOrg;

namespace Platform.Integrations.Entity.Mappings.Validators;

public sealed class DepartmentRoleAssignmentValidator : AbstractValidator<DepartmentRoleAssignment>
{
    public DepartmentRoleAssignmentValidator()
    {
        RuleFor(x => x.OrganizationCode)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");

        RuleFor(x => x.DepartmentCode)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");

        RuleFor(x => x.EmployeeNumber)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");

        RuleFor(x => x.RoleCode)
            .NotEmpty()
            .WithMessage("{PropertyName} must be present for value {PropertyValue}.");
    }
}
