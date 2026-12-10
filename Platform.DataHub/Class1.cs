using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Platform.Organization.Domain;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Reflection.Emit;
using System.Threading;
using System.Threading.Tasks;
using OrganizationModel = global::Platform.Organization.Domain.Organization;
namespace Platform.DataHub;

// ============================================================
// Configuration
// ============================================================

public sealed record DataHubOptions(
    string OrganizationClient,
    string EmploymentCompany,
    DataHubUserIdSource UserIdSource);

public enum DataHubUserIdSource
{
    UserName = 1,
    InternalId = 2
}

// ============================================================
// Dependency Injection
// ============================================================

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddDataHub(
        this IServiceCollection services,
        string connectionString,
        DataHubOptions options)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentException.ThrowIfNullOrWhiteSpace(connectionString);
        ArgumentNullException.ThrowIfNull(options);

        ArgumentException.ThrowIfNullOrWhiteSpace(
            options.OrganizationClient);

        ArgumentException.ThrowIfNullOrWhiteSpace(
            options.EmploymentCompany);

        if (!Enum.IsDefined(options.UserIdSource))
        {
            throw new ArgumentOutOfRangeException(nameof(options));
        }

        services.AddSingleton(options);

        services.TryAddSingleton<TimeProvider>(
            TimeProvider.System);

        services.AddDbContext<DataHubDbContext>(builder =>
        {
            builder.UseSqlServer(connectionString);

            builder.UseQueryTrackingBehavior(
                QueryTrackingBehavior.NoTracking);
        });

        services.TryAddScoped<
            IDataHubMembershipMapper,
            DataHubMembershipMapper>();

        services.AddScoped<
            IOrganizationReader,
            SqlOrganizationReader>();

        return services;
    }
}

// ============================================================
// Entity Framework DbContext
// ============================================================

internal sealed class DataHubDbContext : DbContext
{
    public DataHubDbContext(
        DbContextOptions<DataHubDbContext> options)
        : base(options)
    {
    }

    internal DbSet<DataHubDepartment> Departments =>
        Set<DataHubDepartment>();

    internal DbSet<DataHubEmployment> Employments =>
        Set<DataHubEmployment>();

    protected override void OnModelCreating(
        ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder.ApplyConfiguration(
            new DepartmentConfiguration());

        modelBuilder.ApplyConfiguration(
            new EmploymentConfiguration());
    }
}

// ============================================================
// Database Entities
// ============================================================

internal sealed class DataHubDepartment
{
    public string? Client { get; init; }

    public string? Id { get; init; }

    public string? Name { get; init; }

    public string? ParentId { get; init; }
}

public sealed class DataHubEmployment
{
    public string? InternalId { get; init; }

    public string? UserName { get; init; }

    public string? GivenName { get; init; }

    public string? Surname { get; init; }

    public string? Title { get; init; }

    public string? Company { get; init; }

    public string? DepartmentId { get; init; }

    public string? DepartmentName { get; init; }

    public string? PositionId { get; init; }

    public string? IsPrimaryPosition { get; init; }

    public decimal? EmploymentPercentage { get; init; }

    public string? ManagerId { get; init; }

    public string? ManagerUserName { get; init; }

    public DateTimeOffset? ValidFrom { get; init; }

    public DateTimeOffset? ValidTo { get; init; }
}

// ============================================================
// Entity Framework Configuration
// ============================================================

internal sealed class DepartmentConfiguration
    : IEntityTypeConfiguration<DataHubDepartment>
{
    public void Configure(
        EntityTypeBuilder<DataHubDepartment> builder)
    {
        builder.HasNoKey();

        builder.ToTable(
            "Generated_ska100_bht_org",
            "dbo",
            table => table.ExcludeFromMigrations());

        builder.Property(x => x.Client)
            .HasColumnName("client")
            .IsUnicode(false)
            .HasMaxLength(25);

        builder.Property(x => x.Id)
            .HasColumnName("org_enhet")
            .IsUnicode(false)
            .HasMaxLength(27);

        builder.Property(x => x.Name)
            .HasColumnName("org_enhet_navn")
            .IsUnicode(false)
            .HasMaxLength(255);

        builder.Property(x => x.ParentId)
            .HasColumnName("overordnet_org_enhet")
            .IsUnicode(false)
            .HasMaxLength(25);
    }
}

internal sealed class EmploymentConfiguration
    : IEntityTypeConfiguration<DataHubEmployment>
{
    public void Configure(
        EntityTypeBuilder<DataHubEmployment> builder)
    {
        builder.HasNoKey();

        builder.ToTable(
            "Generated_symmetry_bmu",
            "dbo",
            table => table.ExcludeFromMigrations());

        builder.Property(x => x.InternalId)
            .HasColumnName("internalId")
            .HasMaxLength(50);

        builder.Property(x => x.UserName)
            .HasColumnName("userName")
            .HasColumnType("varchar(max)");

        builder.Property(x => x.GivenName)
            .HasColumnName("givenName")
            .HasMaxLength(100);

        builder.Property(x => x.Surname)
            .HasColumnName("surname")
            .HasMaxLength(100);

        builder.Property(x => x.Title)
            .HasColumnName("workTitle")
            .HasColumnType("nvarchar(max)");

        builder.Property(x => x.Company)
            .HasColumnName("company")
            .HasMaxLength(50);

        builder.Property(x => x.DepartmentId)
            .HasColumnName("unitId")
            .HasMaxLength(255);

        builder.Property(x => x.DepartmentName)
            .HasColumnName("department")
            .HasColumnType("nvarchar(max)");

        builder.Property(x => x.PositionId)
            .HasColumnName("workNumber")
            .HasMaxLength(50);

        builder.Property(x => x.IsPrimaryPosition)
            .HasColumnName("isPrimaryPosition")
            .IsUnicode(false)
            .HasMaxLength(1);

        builder.Property(x => x.EmploymentPercentage)
            .HasColumnName("employmentPercent")
            .HasPrecision(18, 8);

        builder.Property(x => x.ManagerId)
            .HasColumnName("managerId")
            .HasColumnType("nvarchar(max)");

        builder.Property(x => x.ManagerUserName)
            .HasColumnName("managerUsername")
            .IsUnicode(false)
            .HasMaxLength(50);

        builder.Property(x => x.ValidFrom)
            .HasColumnName("dateValidFrom");

        builder.Property(x => x.ValidTo)
            .HasColumnName("dateExpire");
    }
}

// ============================================================
// Membership Mapping Strategy
// ============================================================

public interface IDataHubMembershipMapper
{
    DepartmentEmployee Map(DataHubEmployment employment);
}

internal sealed class DataHubMembershipMapper
    : IDataHubMembershipMapper
{
    private readonly DataHubOptions options;

    public DataHubMembershipMapper(DataHubOptions options)
    {
        this.options = options;
    }

    public DepartmentEmployee Map(
        DataHubEmployment employment)
    {
        ArgumentNullException.ThrowIfNull(employment);

        var sourceId = options.UserIdSource switch
        {
            DataHubUserIdSource.UserName =>
                employment.UserName,

            DataHubUserIdSource.InternalId =>
                employment.InternalId,

            _ => throw new InvalidOperationException(
                "Unsupported user identifier source.")
        };

        var userId = DataHubValue.Required(
            sourceId,
            "Employee user identifier");

        var displayName = string.Join(
            " ",
            new[]
            {
                employment.GivenName,
                employment.Surname
            }
            .Where(value => !string.IsNullOrWhiteSpace(value))
            .Select(value => value!.Trim()));

        return new DepartmentEmployee(
            userId,
            DataHubValue.Normalize(displayName),
            DataHubValue.Normalize(employment.Title),
            Array.Empty<OrganizationRole>());
    }
}

// ============================================================
// Organization Reader
// ============================================================

internal sealed class SqlOrganizationReader
    : IOrganizationReader
{
    private readonly DataHubDbContext context;
    private readonly DataHubOptions options;
    private readonly IDataHubMembershipMapper membershipMapper;
    private readonly TimeProvider timeProvider;

    public SqlOrganizationReader(
        DataHubDbContext context,
        DataHubOptions options,
        IDataHubMembershipMapper membershipMapper,
        TimeProvider timeProvider)
    {
        this.context = context;
        this.options = options;
        this.membershipMapper = membershipMapper;
        this.timeProvider = timeProvider;
    }

    public async Task<OrganizationModel> ReadAsync(
        CancellationToken cancellationToken)
    {
        var asOf = timeProvider.GetUtcNow();

        var departments = await context.Departments
            .AsNoTracking()
            .Where(x =>
                x.Client == options.OrganizationClient)
            .ToListAsync(cancellationToken);

        var employments = await context.Employments
            .AsNoTracking()
            .Where(x =>
                x.Company == options.EmploymentCompany)
            .Where(x =>
                x.ValidFrom == null ||
                x.ValidFrom <= asOf)
            .Where(x =>
                x.ValidTo == null ||
                x.ValidTo >= asOf)
            .ToListAsync(cancellationToken);

        return OrganizationMapper.Map(
            departments,
            employments,
            membershipMapper,
            cancellationToken);
    }
}

// ============================================================
// Organization Mapping
// ============================================================

internal static class OrganizationMapper
{
    public static OrganizationModel Map(
        IReadOnlyCollection<DataHubDepartment> departments,
        IReadOnlyCollection<DataHubEmployment> employments,
        IDataHubMembershipMapper membershipMapper,
        CancellationToken cancellationToken)
    {
        var nodes = CreateNodes(departments);

        ValidateParentReferences(nodes);

        var employees = CreateEmployees(
            employments,
            nodes,
            membershipMapper,
            cancellationToken);

        return BuildOrganization(
            nodes,
            employees,
            cancellationToken);
    }

    private static Dictionary<string, DepartmentNode> CreateNodes(
        IEnumerable<DataHubDepartment> departments)
    {
        var nodes = new Dictionary<string, DepartmentNode>(
            StringComparer.Ordinal);

        foreach (var department in departments)
        {
            var node = new DepartmentNode(
                DataHubValue.Required(
                    department.Id,
                    "Department identifier"),

                DataHubValue.Required(
                    department.Name,
                    "Department name"),

                DataHubValue.Normalize(department.ParentId));

            if (nodes.TryGetValue(node.Id, out var existing))
            {
                if (existing != node)
                {
                    throw new DataHubIntegrityException(
                        $"Conflicting department '{node.Id}'.");
                }

                continue;
            }

            nodes.Add(node.Id, node);
        }

        if (nodes.Count == 0)
        {
            throw new DataHubIntegrityException(
                "No departments were returned from DataHub.");
        }

        return nodes;
    }

    private static void ValidateParentReferences(
        IReadOnlyDictionary<string, DepartmentNode> nodes)
    {
        foreach (var node in nodes.Values)
        {
            if (node.ParentId is null)
            {
                continue;
            }

            if (!nodes.ContainsKey(node.ParentId))
            {
                throw new DataHubIntegrityException(
                    $"Department '{node.Id}' references " +
                    $"unknown parent '{node.ParentId}'.");
            }

            if (StringComparer.Ordinal.Equals(
                node.Id,
                node.ParentId))
            {
                throw new DataHubIntegrityException(
                    $"Department '{node.Id}' references itself.");
            }
        }
    }

    private static Dictionary<string, List<DepartmentEmployee>>
        CreateEmployees(
            IEnumerable<DataHubEmployment> employments,
            IReadOnlyDictionary<string, DepartmentNode> nodes,
            IDataHubMembershipMapper membershipMapper,
            CancellationToken cancellationToken)
    {
        var result =
            new Dictionary<string, List<DepartmentEmployee>>(
                StringComparer.Ordinal);

        foreach (var employment in employments)
        {
            cancellationToken.ThrowIfCancellationRequested();

            var departmentId = DataHubValue.Required(
                employment.DepartmentId,
                "Employment department identifier");

            if (!nodes.ContainsKey(departmentId))
            {
                throw new DataHubIntegrityException(
                    $"Employment references unknown " +
                    $"department '{departmentId}'.");
            }

            var employee = membershipMapper.Map(employment);

            if (!result.TryGetValue(
                departmentId,
                out var departmentEmployees))
            {
                departmentEmployees = new List<DepartmentEmployee>();

                result.Add(
                    departmentId,
                    departmentEmployees);
            }

            departmentEmployees.Add(employee);
        }

        foreach (var departmentId in result.Keys.ToArray())
        {
            result[departmentId] = ConsolidateEmployees(
                departmentId,
                result[departmentId]);
        }

        return result;
    }

    private static List<DepartmentEmployee> ConsolidateEmployees(
        string departmentId,
        IEnumerable<DepartmentEmployee> employees)
    {
        var result = new List<DepartmentEmployee>();

        var groups = employees.GroupBy(
            employee => employee.UserId,
            StringComparer.Ordinal);

        foreach (var group in groups)
        {
            var first = group.First();

            foreach (var employee in group)
            {
                var equivalent =
                    StringComparer.Ordinal.Equals(
                        first.Title,
                        employee.Title)
                    &&
                    StringComparer.Ordinal.Equals(
                        first.DisplayName,
                        employee.DisplayName)
                    &&
                    first.Roles.ToHashSet()
                        .SetEquals(employee.Roles);

                if (!equivalent)
                {
                    throw new DataHubIntegrityException(
                        $"Conflicting memberships for user " +
                        $"'{group.Key}' in department " +
                        $"'{departmentId}'.");
                }
            }

            result.Add(first);
        }

        return result
            .OrderBy(x => x.UserId, StringComparer.Ordinal)
            .ToList();
    }

    private static OrganizationModel BuildOrganization(
        IReadOnlyDictionary<string, DepartmentNode> nodes,
        IReadOnlyDictionary<string, List<DepartmentEmployee>>
            employees,
        CancellationToken cancellationToken)
    {
        var children = nodes.Values
            .Where(node => node.ParentId is not null)
            .ToLookup(
                node => node.ParentId!,
                StringComparer.Ordinal);

        var remainingChildren = nodes.Values.ToDictionary(
            node => node.Id,
            node => children[node.Id].Count(),
            StringComparer.Ordinal);

        var pending = new Queue<DepartmentNode>(
            nodes.Values.Where(
                node => remainingChildren[node.Id] == 0));

        var constructed =
            new Dictionary<string, Department>(
                StringComparer.Ordinal);

        while (pending.TryDequeue(out var node))
        {
            cancellationToken.ThrowIfCancellationRequested();

            var childDepartments = children[node.Id]
                .OrderBy(child => child.Id, StringComparer.Ordinal)
                .Select(child => constructed[child.Id])
                .ToArray();

            IEnumerable<DepartmentEmployee> departmentEmployees =
                employees.TryGetValue(
                    node.Id,
                    out var members)
                    ? members
                    : Array.Empty<DepartmentEmployee>();

            var department = new Department(
                node.Id,
                node.Name,
                childDepartments,
                departmentEmployees);

            constructed.Add(node.Id, department);

            if (node.ParentId is not null)
            {
                remainingChildren[node.ParentId]--;

                if (remainingChildren[node.ParentId] == 0)
                {
                    pending.Enqueue(nodes[node.ParentId]);
                }
            }
        }

        if (constructed.Count != nodes.Count)
        {
            var unresolved = nodes.Keys
                .Except(
                    constructed.Keys,
                    StringComparer.Ordinal)
                .OrderBy(id => id, StringComparer.Ordinal);

            throw new DataHubIntegrityException(
                "Circular organization hierarchy detected. " +
                $"Unresolved departments: {string.Join(", ", unresolved)}");
        }

        var roots = nodes.Values
            .Where(node => node.ParentId is null)
            .OrderBy(node => node.Id, StringComparer.Ordinal)
            .Select(node => constructed[node.Id])
            .ToArray();

        return new OrganizationModel(roots);
    }

    private sealed record DepartmentNode(
        string Id,
        string Name,
        string? ParentId);
}

// ============================================================
// Value Normalization
// ============================================================

internal static class DataHubValue
{
    public static string? Normalize(string? value)
    {
        return string.IsNullOrWhiteSpace(value)
            ? null
            : value.Trim();
    }

    public static string Required(
        string? value,
        string description)
    {
        return Normalize(value)
            ?? throw new DataHubIntegrityException(
                $"{description} is missing.");
    }
}

// ============================================================
// Exceptions
// ============================================================

public sealed class DataHubIntegrityException
    : InvalidOperationException
{
    public DataHubIntegrityException(string message)
        : base(message)
    {
    }
}