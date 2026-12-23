using KS_DomainModel.DphOrg;
using FluentValidation;
using Libraries.OpenAPI.Generated.Models;
using Mapster;

namespace Platform.Integrations.Entity.Mappings;

public interface IEntityMapper
{
    Avdeling ToKiotaModel(Department source);
    Stilling ToKiotaModel(DepartmentRoleAssignment source);
    EndreAvdelingerRequest ToEndreAvdelingerRequest(IEnumerable<Department> departments);
    LeggTilAvdelingerRequest ToLeggTilAvdelingerRequest(IEnumerable<Department> departments);
    FullSynkAvdelingerRequest ToFullSynkAvdelingerRequest(IEnumerable<Department> departments);
    SlettAvdelingerRequest ToSlettAvdelingerRequest(IEnumerable<Department> departments);
    EndreStillingerRequest ToEndreStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments);
    LeggTilStillingerRequest ToLeggTilStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments);
    FullSynkStillingerRequest ToFullSynkStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments);
    SlettStillingerRequest ToSlettStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments);
    StillingId ToStillingId(DepartmentRoleAssignment source);
}

public sealed class EntityMapper(
    IValidator<Department> departmentValidator,
    IValidator<DepartmentRoleAssignment> assignmentValidator) : IEntityMapper
{
    private static readonly TypeAdapterConfig Config = CreateConfig();

    public Avdeling ToKiotaModel(Department source)
    {
        ArgumentNullException.ThrowIfNull(source);
        departmentValidator.ValidateAndThrow(source);

        return source.Adapt<Avdeling>(Config);
    }

    public Stilling ToKiotaModel(DepartmentRoleAssignment source)
    {
        ArgumentNullException.ThrowIfNull(source);
        assignmentValidator.ValidateAndThrow(source);

        return source.Adapt<Stilling>(Config);
    }

    public EndreAvdelingerRequest ToEndreAvdelingerRequest(IEnumerable<Department> departments)
        => new()
        {
            Avdelinger = departments
                .Select(ToKiotaModel)
                .ToList()
        };

    public LeggTilAvdelingerRequest ToLeggTilAvdelingerRequest(IEnumerable<Department> departments)
        => new()
        {
            Avdelinger = departments
                .Select(ToKiotaModel)
                .ToList()
        };

    public FullSynkAvdelingerRequest ToFullSynkAvdelingerRequest(IEnumerable<Department> departments)
        => new()
        {
            Avdelinger = departments
                .Select(ToKiotaModel)
                .ToList()
        };

    public SlettAvdelingerRequest ToSlettAvdelingerRequest(IEnumerable<Department> departments)
        => new()
        {
            Avdelinger = departments
                .Select(x => x.DepartmentCode)
                .ToList()
        };

    public EndreStillingerRequest ToEndreStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments)
        => new()
        {
            Stillinger = assignments
                .Select(ToKiotaModel)
                .ToList()
        };

    public LeggTilStillingerRequest ToLeggTilStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments)
        => new()
        {
            Stillinger = assignments
                .Select(ToKiotaModel)
                .ToList()
        };

    public FullSynkStillingerRequest ToFullSynkStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments)
        => new()
        {
            Stillinger = assignments
                .Select(ToKiotaModel)
                .ToList()
        };

    public SlettStillingerRequest ToSlettStillingerRequest(IEnumerable<DepartmentRoleAssignment> assignments)
        => new()
        {
            Stillinger = assignments
                .Select(ToStillingId)
                .ToList()
        };

    public StillingId ToStillingId(DepartmentRoleAssignment source)
    {
        ArgumentNullException.ThrowIfNull(source);
        assignmentValidator.ValidateAndThrow(source);

        return source.Adapt<StillingId>(Config);
    }

    private static TypeAdapterConfig CreateConfig()
    {
        var config = new TypeAdapterConfig();

        config.NewConfig<Department, Avdeling>()
            .Map(dest => dest.AvdelingsId, src => src.DepartmentCode)
            .Map(dest => dest.ForeldreId, src => src.ParentDepartmentCode)
            .Map(dest => dest.Navn, src => src.Name);

        config.NewConfig<DepartmentRoleAssignment, StillingId>()
            .Map(dest => dest.AvdelingsId, src => src.DepartmentCode)
            .Map(dest => dest.BrukerId, src => src.Employee != null && !string.IsNullOrWhiteSpace(src.Employee.FiksExternalId)
                ? src.Employee.FiksExternalId
                : src.EmployeeNumber);

        config.NewConfig<DepartmentRoleAssignment, Stilling>()
            .Map(dest => dest.AvdelingsId, src => src.DepartmentCode)
            .Map(dest => dest.BrukerId, src => src.Employee != null && !string.IsNullOrWhiteSpace(src.Employee.FiksExternalId)
                ? src.Employee.FiksExternalId
                : src.EmployeeNumber)
            .Map(dest => dest.Roller, src => CreateRoles(src.RoleCode))
            .Map(dest => dest.Tittel, src => ResolveTitle(src));

        return config;
    }

    private static List<Rolle?>? CreateRoles(string? roleCode)
    {
        var role = MapRole(roleCode);
        return role is null ? null : new List<Rolle?> { role };
    }

    private static string? ResolveTitle(DepartmentRoleAssignment source)
        => source.Employee?.Employments
            .Select(x => x.JobClassification?.Title)
            .FirstOrDefault(title => !string.IsNullOrWhiteSpace(title));

    private static Rolle? MapRole(string? roleCode)
    {
        if (string.IsNullOrWhiteSpace(roleCode))
        {
            return null;
        }

        return roleCode.Trim().ToLowerInvariant() switch
        {
            "reports" or "rapporter" => Rolle.Rapporter,
            "manager" or "leder" => Rolle.Leder,
            "subjectlead" or "subject_lead" or "fagansvarlig" => Rolle.Fagansvarlig,
            "contentproducer" or "content_producer" or "innholdsprodusent" => Rolle.Innholdsprodusent,
            "lecturer" or "foreleser" => Rolle.Foreleser,
            _ => null
        };
    }
}
