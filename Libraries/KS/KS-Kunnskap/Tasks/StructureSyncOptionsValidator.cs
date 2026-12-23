using FluentValidation;

namespace KS_Kunnskap.Tasks;

public sealed class StructureSyncOptionsValidator : AbstractValidator<StructureSyncOptions>
{
    public StructureSyncOptionsValidator()
    {
        RuleFor(options => options.FiksOrgId)
            .NotEqual(Guid.Empty).WithMessage("StructureSync:FiksOrgId must be a non-empty GUID.");

        RuleFor(options => options.InputFilePath)
            .NotEmpty().WithMessage("Structure sync input file path is required.");

        RuleFor(options => options.Operation)
            .IsInEnum().WithMessage("Structure sync operation must be FullSync, Add, Update or Delete.");
    }
}
