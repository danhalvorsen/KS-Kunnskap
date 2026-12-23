using KS_DomainModel.DphOrg;
using Microsoft.EntityFrameworkCore;
using OrganizationEntity = KS_DomainModel.DphOrg.Organization;

namespace Platform.DPH_ORG.Persistence;

public sealed class DphOrgDbContext : DbContext
{
    public DphOrgDbContext(DbContextOptions<DphOrgDbContext> options)
        : base(options)
    {
        ChangeTracker.QueryTrackingBehavior = QueryTrackingBehavior.NoTracking;
        ChangeTracker.AutoDetectChangesEnabled = false;
    }

    public DbSet<OrganizationEntity> Organizations => Set<OrganizationEntity>();
    public DbSet<Department> Departments => Set<Department>();
    public DbSet<Employee> Employees => Set<Employee>();
    public DbSet<EmploymentType> EmploymentTypes => Set<EmploymentType>();
    public DbSet<JobClassification> JobClassifications => Set<JobClassification>();
    public DbSet<Position> Positions => Set<Position>();
    public DbSet<Employment> Employments => Set<Employment>();
    public DbSet<EmploymentDepartment> EmploymentDepartments => Set<EmploymentDepartment>();
    public DbSet<AssignmentRole> AssignmentRoles => Set<AssignmentRole>();
    public DbSet<DepartmentRoleAssignment> DepartmentRoleAssignments => Set<DepartmentRoleAssignment>();
    public DbSet<Leader> Leaders => Set<Leader>();
    public DbSet<DepartmentEmployee> DepartmentEmployees => Set<DepartmentEmployee>();
    public DbSet<DepartmentLeadership> DepartmentLeaderships => Set<DepartmentLeadership>();
    public DbSet<ReportingRelationship> ReportingRelationships => Set<ReportingRelationship>();

    public override int SaveChanges()
        => throw new InvalidOperationException("DphOrgDbContext is read-only.");

    public override int SaveChanges(bool acceptAllChangesOnSuccess)
        => throw new InvalidOperationException("DphOrgDbContext is read-only.");

    public override Task<int> SaveChangesAsync(CancellationToken cancellationToken = default)
        => throw new InvalidOperationException("DphOrgDbContext is read-only.");

    public override Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken cancellationToken = default)
        => throw new InvalidOperationException("DphOrgDbContext is read-only.");

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);
        modelBuilder.HasDefaultSchema("hr");
        modelBuilder.ApplyConfigurationsFromAssembly(typeof(DphOrgDbContext).Assembly);
    }
}
