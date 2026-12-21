using AwesomeAssertions;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Platform.DPH_ORG.Configuration;
using Platform.DPH_ORG.Persistence;
using Platform.DPH_ORG.Tests.Composition;
using Xunit;

namespace Platform.DPH_ORG.Tests.Persistence;

public sealed class DphOrgDbContextIntegrationTests
{
    private static Microsoft.Extensions.Configuration.IConfiguration RequireLiveConfiguration()
    {
        var configuration = DphOrgTestHost.BuildLocalConfiguration();
        var connectionString = configuration[$"{DphOrgOptions.SectionName}:ConnectionString"];

        Skip.If(
            string.IsNullOrWhiteSpace(connectionString)
            || connectionString.Contains("SERVERNAME", StringComparison.OrdinalIgnoreCase),
            "DphOrg:ConnectionString is not configured for live SQL Server integration testing.");

        return configuration;
    }

    [SkippableFact]
    public async Task CanConnectAndQueryAllHrTables()
    {
        var configuration = RequireLiveConfiguration();

        await DphOrgTestHost.RunWithServiceAsync<DphOrgDbContext>(
            configuration,
            async (dbContext, cancellationToken) =>
            {
                (await dbContext.Database.CanConnectAsync(cancellationToken)).Should().BeTrue();

                (await dbContext.Organizations.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.AssignmentRoles.AnyAsync(cancellationToken)).Should().BeTrue();

                var assignmentRoles = await dbContext.AssignmentRoles.ToListAsync(cancellationToken);
                assignmentRoles.Select(r => r.RoleCode).Should().Contain(["Member", "Leader", "DeputyLeader"]);

                (await dbContext.Departments.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.Employees.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.EmploymentTypes.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.JobClassifications.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.Positions.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.Employments.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.EmploymentDepartments.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.DepartmentRoleAssignments.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.Leaders.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.DepartmentEmployees.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.DepartmentLeaderships.AnyAsync(cancellationToken)).Should().BeTrue();
                (await dbContext.ReportingRelationships.AnyAsync(cancellationToken)).Should().BeTrue();
            });
    }

    [SkippableFact]
    public async Task CanLoadNavigationPropertiesAcrossSchema()
    {
        var configuration = RequireLiveConfiguration();

        await DphOrgTestHost.RunWithServiceAsync<DphOrgDbContext>(
            configuration,
            async (dbContext, cancellationToken) =>
            {
                var employment = await dbContext.Employments
                    .AsNoTracking()
                    .Include(x => x.Employee)
                    .Include(x => x.Position)
                    .Include(x => x.EmploymentType)
                    .Include(x => x.JobClassification)
                    .Include(x => x.EmploymentDepartments)
                    .FirstOrDefaultAsync(x => x.PositionNumber != null, cancellationToken);

                employment.Should().NotBeNull();
                employment!.Employee.Should().NotBeNull();
                employment.Position.Should().NotBeNull();
                employment.Position!.EmployeeNumber.Should().Be(employment.EmployeeNumber);

                var leadership = await dbContext.DepartmentLeaderships
                    .AsNoTracking()
                    .Include(x => x.Leader)
                    .Include(x => x.RoleAssignment)
                    .FirstOrDefaultAsync(cancellationToken);

                leadership.Should().NotBeNull();
                leadership!.Leader.Should().NotBeNull();
                leadership.RoleAssignment.Should().NotBeNull();
            });
    }

    [Fact]
    public async Task ContextIsConfiguredReadOnlyWithNoTracking()
    {
        var configuration = new Microsoft.Extensions.Configuration.ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                [$"{DphOrgOptions.SectionName}:ConnectionString"] = "Server=localhost;Database=DPH_ORG;Integrated Security=True;"
            })
            .Build();

        await DphOrgTestHost.RunWithServiceAsync<DphOrgDbContext>(
            configuration,
            async (dbContext, cancellationToken) =>
            {
                dbContext.ChangeTracker.QueryTrackingBehavior.Should().Be(QueryTrackingBehavior.NoTracking);
                dbContext.ChangeTracker.AutoDetectChangesEnabled.Should().BeFalse();

                Func<Task> save = () => dbContext.SaveChangesAsync(cancellationToken);
                await save.Should().ThrowAsync<InvalidOperationException>()
                    .WithMessage("DphOrgDbContext is read-only.");
            });
    }
}
