using KS_DomainModel.DphOrg;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using OrganizationEntity = KS_DomainModel.DphOrg.Organization;

namespace Platform.DPH_ORG.Persistence.Configurations;

internal sealed class OrganizationConfiguration : IEntityTypeConfiguration<OrganizationEntity>
{
    public void Configure(EntityTypeBuilder<OrganizationEntity> builder)
    {
        builder.ToTable("Organization", "hr", t =>
            t.HasCheckConstraint("CK_Organization_Code", "LEN(TRIM(OrganizationCode)) > 0"));

        builder.HasKey(x => x.OrganizationCode).HasName("PK_Organization");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.Name).HasMaxLength(255).IsRequired();
        builder.Property(x => x.RegistrationNumber).HasMaxLength(50);
    }
}

internal sealed class DepartmentConfiguration : IEntityTypeConfiguration<Department>
{
    public void Configure(EntityTypeBuilder<Department> builder)
    {
        builder.ToTable("Department", "hr", t =>
        {
            t.HasCheckConstraint("CK_Department_Code", "LEN(TRIM(DepartmentCode)) > 0");
            t.HasCheckConstraint("CK_Department_NotOwnParent", "ParentDepartmentCode IS NULL OR DepartmentCode <> ParentDepartmentCode");
        });

        builder.HasKey(x => new { x.OrganizationCode, x.DepartmentCode }).HasName("PK_Department");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.DepartmentCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.Name).HasMaxLength(255).IsRequired();
        builder.Property(x => x.ParentDepartmentCode).HasMaxLength(100);

        builder.HasIndex(x => new { x.OrganizationCode, x.ParentDepartmentCode })
            .HasDatabaseName("IX_Department_ParentDepartment");

        builder.HasOne(x => x.Organization)
            .WithMany(x => x.Departments)
            .HasForeignKey(x => x.OrganizationCode)
            .HasConstraintName("FK_Department_Organization")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.ParentDepartment)
            .WithMany(x => x.ChildDepartments)
            .HasForeignKey(x => new { x.OrganizationCode, x.ParentDepartmentCode })
            .HasPrincipalKey(x => new { x.OrganizationCode, x.DepartmentCode })
            .HasConstraintName("FK_Department_ParentDepartment")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class EmployeeConfiguration : IEntityTypeConfiguration<Employee>
{
    public void Configure(EntityTypeBuilder<Employee> builder)
    {
        builder.ToTable("Employee", "hr", t =>
        {
            t.HasCheckConstraint("CK_Employee_Number", "LEN(TRIM(EmployeeNumber)) > 0");
            t.HasCheckConstraint(
                "CK_Employee_NationalIdentityNumber",
                "NationalIdentityNumber IS NULL OR (DATALENGTH(NationalIdentityNumber) = 11 AND NationalIdentityNumber COLLATE Latin1_General_100_BIN2 NOT LIKE '%[^0-9]%')");
        });

        builder.HasKey(x => new { x.OrganizationCode, x.EmployeeNumber }).HasName("PK_Employee");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.FirstName).HasMaxLength(255);
        builder.Property(x => x.LastName).HasMaxLength(255);
        builder.Property(x => x.NationalIdentityNumber).HasMaxLength(11).IsUnicode(false);
        builder.Property(x => x.FiksExternalId).HasMaxLength(256);

        builder.HasOne(x => x.Organization)
            .WithMany(x => x.Employees)
            .HasForeignKey(x => x.OrganizationCode)
            .HasConstraintName("FK_Employee_Organization")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class EmploymentTypeConfiguration : IEntityTypeConfiguration<EmploymentType>
{
    public void Configure(EntityTypeBuilder<EmploymentType> builder)
    {
        builder.ToTable("EmploymentType", "hr", t =>
            t.HasCheckConstraint("CK_EmploymentType_Code", "LEN(TRIM(TypeCode)) > 0"));

        builder.HasKey(x => new { x.OrganizationCode, x.TypeCode }).HasName("PK_EmploymentType");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.TypeCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.Name).HasMaxLength(255);

        builder.HasOne(x => x.Organization)
            .WithMany(x => x.EmploymentTypes)
            .HasForeignKey(x => x.OrganizationCode)
            .HasConstraintName("FK_EmploymentType_Organization")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class JobClassificationConfiguration : IEntityTypeConfiguration<JobClassification>
{
    public void Configure(EntityTypeBuilder<JobClassification> builder)
    {
        builder.ToTable("JobClassification", "hr", t =>
            t.HasCheckConstraint("CK_JobClassification_Code", "LEN(TRIM(ClassificationCode)) > 0"));

        builder.HasKey(x => new { x.OrganizationCode, x.ClassificationCode }).HasName("PK_JobClassification");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.ClassificationCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.Title).HasMaxLength(255);

        builder.HasOne(x => x.Organization)
            .WithMany(x => x.JobClassifications)
            .HasForeignKey(x => x.OrganizationCode)
            .HasConstraintName("FK_JobClassification_Organization")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class PositionConfiguration : IEntityTypeConfiguration<Position>
{
    public void Configure(EntityTypeBuilder<Position> builder)
    {
        builder.ToTable("Position", "hr", t =>
            t.HasCheckConstraint("CK_Position_Number", "LEN(TRIM(PositionNumber)) > 0"));

        builder.HasKey(x => new { x.OrganizationCode, x.EmployeeNumber, x.PositionNumber }).HasName("PK_Position");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.PositionNumber).HasMaxLength(100).IsRequired();

        builder.HasOne(x => x.Employee)
            .WithMany(x => x.Positions)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasConstraintName("FK_Position_Employee")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class EmploymentConfiguration : IEntityTypeConfiguration<Employment>
{
    public void Configure(EntityTypeBuilder<Employment> builder)
    {
        builder.ToTable("Employment", "hr", t =>
        {
            t.HasCheckConstraint("CK_Employment_Number", "LEN(TRIM(EmploymentNumber)) > 0");
            t.HasCheckConstraint("CK_Employment_Percentage", "EmploymentPercentage IS NULL OR EmploymentPercentage BETWEEN 0 AND 100");
            t.HasCheckConstraint("CK_Employment_Dates", "ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo");
        });

        builder.HasKey(x => x.EmploymentNumber).HasName("PK_Employment");
        builder.HasAlternateKey(x => new { x.OrganizationCode, x.EmploymentNumber })
            .HasName("UQ_Employment_Organization_EmploymentNumber");

        builder.Property(x => x.EmploymentNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.PositionNumber).HasMaxLength(100);
        builder.Property(x => x.EmploymentTypeCode).HasMaxLength(50);
        builder.Property(x => x.ClassificationCode).HasMaxLength(100);
        builder.Property(x => x.EmploymentPercentage).HasPrecision(18, 8);
        builder.Property(x => x.ValidFrom).HasColumnType("datetimeoffset(7)");
        builder.Property(x => x.ValidTo).HasColumnType("datetimeoffset(7)");

        builder.HasIndex(x => new { x.OrganizationCode, x.EmployeeNumber }).HasDatabaseName("IX_Employment_Employee");
        builder.HasIndex(x => new { x.OrganizationCode, x.EmployeeNumber, x.PositionNumber }).HasDatabaseName("IX_Employment_Position");
        builder.HasIndex(x => new { x.OrganizationCode, x.EmploymentTypeCode }).HasDatabaseName("IX_Employment_EmploymentType");
        builder.HasIndex(x => new { x.OrganizationCode, x.ClassificationCode }).HasDatabaseName("IX_Employment_JobClassification");

        builder.HasOne(x => x.Employee)
            .WithMany(x => x.Employments)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasConstraintName("FK_Employment_Employee")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.Position)
            .WithMany(x => x.Employments)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmployeeNumber, x.PositionNumber })
            .HasPrincipalKey(x => new { x.OrganizationCode, x.EmployeeNumber, x.PositionNumber })
            .HasConstraintName("FK_Employment_Position")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.EmploymentType)
            .WithMany(x => x.Employments)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmploymentTypeCode })
            .HasConstraintName("FK_Employment_EmploymentType")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.JobClassification)
            .WithMany(x => x.Employments)
            .HasForeignKey(x => new { x.OrganizationCode, x.ClassificationCode })
            .HasPrincipalKey(x => new { x.OrganizationCode, x.ClassificationCode })
            .HasConstraintName("FK_Employment_JobClassification")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class EmploymentDepartmentConfiguration : IEntityTypeConfiguration<EmploymentDepartment>
{
    public void Configure(EntityTypeBuilder<EmploymentDepartment> builder)
    {
        builder.ToTable("EmploymentDepartment", "hr", t =>
        {
            t.HasCheckConstraint("CK_EmploymentDepartment_Percentage", "AllocationPercentage IS NULL OR AllocationPercentage BETWEEN 0 AND 100");
            t.HasCheckConstraint("CK_EmploymentDepartment_Dates", "ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo");
        });

        builder.HasKey(x => new { x.OrganizationCode, x.EmploymentNumber, x.DepartmentCode })
            .HasName("PK_EmploymentDepartment");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmploymentNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.DepartmentCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.AllocationPercentage).HasPrecision(18, 8);
        builder.Property(x => x.ValidFrom).HasColumnType("datetimeoffset(7)");
        builder.Property(x => x.ValidTo).HasColumnType("datetimeoffset(7)");

        builder.HasIndex(x => new { x.OrganizationCode, x.DepartmentCode })
            .HasDatabaseName("IX_EmploymentDepartment_Department");

        builder.HasOne(x => x.Employment)
            .WithMany(x => x.EmploymentDepartments)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmploymentNumber })
            .HasPrincipalKey(x => new { x.OrganizationCode, x.EmploymentNumber })
            .HasConstraintName("FK_EmploymentDepartment_Employment")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.Department)
            .WithMany(x => x.EmploymentDepartments)
            .HasForeignKey(x => new { x.OrganizationCode, x.DepartmentCode })
            .HasConstraintName("FK_EmploymentDepartment_Department")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class AssignmentRoleConfiguration : IEntityTypeConfiguration<AssignmentRole>
{
    public void Configure(EntityTypeBuilder<AssignmentRole> builder)
    {
        builder.ToTable("AssignmentRole", "hr", t =>
            t.HasCheckConstraint("CK_AssignmentRole_Code", "LEN(TRIM(RoleCode)) > 0"));

        builder.HasKey(x => x.RoleCode).HasName("PK_AssignmentRole");

        builder.Property(x => x.RoleCode).HasMaxLength(30).IsUnicode(false).IsRequired();
        builder.Property(x => x.Name).HasMaxLength(100).IsRequired();

        builder.HasData(
            new AssignmentRole { RoleCode = "Member", Name = "Department member" },
            new AssignmentRole { RoleCode = "Leader", Name = "Department leader" },
            new AssignmentRole { RoleCode = "DeputyLeader", Name = "Deputy department leader" });
    }
}

internal sealed class DepartmentRoleAssignmentConfiguration : IEntityTypeConfiguration<DepartmentRoleAssignment>
{
    public void Configure(EntityTypeBuilder<DepartmentRoleAssignment> builder)
    {
        builder.ToTable("DepartmentRoleAssignment", "hr", t =>
            t.HasCheckConstraint("CK_DepartmentRoleAssignment_Dates", "ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo"));

        builder.HasKey(x => new { x.OrganizationCode, x.DepartmentCode, x.EmployeeNumber, x.RoleCode })
            .HasName("PK_DepartmentRoleAssignment");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.DepartmentCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.RoleCode).HasMaxLength(30).IsUnicode(false).IsRequired();
        builder.Property(x => x.ValidFrom).HasColumnType("datetimeoffset(7)");
        builder.Property(x => x.ValidTo).HasColumnType("datetimeoffset(7)");

        builder.HasIndex(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasDatabaseName("IX_DepartmentRoleAssignment_Employee");
        builder.HasIndex(x => x.RoleCode)
            .HasDatabaseName("IX_DepartmentRoleAssignment_AssignmentRole");

        builder.HasOne(x => x.Department)
            .WithMany(x => x.RoleAssignments)
            .HasForeignKey(x => new { x.OrganizationCode, x.DepartmentCode })
            .HasConstraintName("FK_DepartmentRoleAssignment_Department")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.Employee)
            .WithMany(x => x.RoleAssignments)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasConstraintName("FK_DepartmentRoleAssignment_Employee")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.AssignmentRole)
            .WithMany(x => x.DepartmentRoleAssignments)
            .HasForeignKey(x => x.RoleCode)
            .HasConstraintName("FK_DepartmentRoleAssignment_AssignmentRole")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class LeaderConfiguration : IEntityTypeConfiguration<Leader>
{
    public void Configure(EntityTypeBuilder<Leader> builder)
    {
        builder.ToTable("Leader", "hr");

        builder.HasKey(x => new { x.OrganizationCode, x.EmployeeNumber }).HasName("PK_Leader");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();

        builder.HasOne(x => x.Employee)
            .WithOne(x => x.LeaderProfile)
            .HasForeignKey<Leader>(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasConstraintName("FK_Leader_Employee")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class DepartmentEmployeeConfiguration : IEntityTypeConfiguration<DepartmentEmployee>
{
    public void Configure(EntityTypeBuilder<DepartmentEmployee> builder)
    {
        builder.ToTable("DepartmentEmployee", "hr", t =>
            t.HasCheckConstraint("CK_DepartmentEmployee_RoleCode", "RoleCode = 'Member'"));

        builder.HasKey(x => new { x.OrganizationCode, x.DepartmentCode, x.EmployeeNumber })
            .HasName("PK_DepartmentEmployee");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.DepartmentCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.EmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.RoleCode)
            .HasMaxLength(30)
            .IsUnicode(false)
            .HasDefaultValue("Member")
            .IsRequired();

        builder.HasIndex(x => new { x.OrganizationCode, x.EmployeeNumber })
            .HasDatabaseName("IX_DepartmentEmployee_Employee");

        builder.HasOne(x => x.RoleAssignment)
            .WithOne(x => x.DepartmentEmployeeProjection)
            .HasForeignKey<DepartmentEmployee>(x => new { x.OrganizationCode, x.DepartmentCode, x.EmployeeNumber, x.RoleCode })
            .HasPrincipalKey<DepartmentRoleAssignment>(x => new { x.OrganizationCode, x.DepartmentCode, x.EmployeeNumber, x.RoleCode })
            .HasConstraintName("FK_DepartmentEmployee_DepartmentRoleAssignment")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class DepartmentLeadershipConfiguration : IEntityTypeConfiguration<DepartmentLeadership>
{
    public void Configure(EntityTypeBuilder<DepartmentLeadership> builder)
    {
        builder.ToTable("DepartmentLeadership", "hr", t =>
            t.HasCheckConstraint("CK_DepartmentLeadership_RoleCode", "RoleCode IN ('Leader', 'DeputyLeader')"));

        builder.HasKey(x => new { x.OrganizationCode, x.DepartmentCode, x.LeaderEmployeeNumber, x.RoleCode })
            .HasName("PK_DepartmentLeadership");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.DepartmentCode).HasMaxLength(100).IsRequired();
        builder.Property(x => x.LeaderEmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.RoleCode).HasMaxLength(30).IsUnicode(false).IsRequired();

        builder.HasIndex(x => new { x.OrganizationCode, x.LeaderEmployeeNumber })
            .HasDatabaseName("IX_DepartmentLeadership_Leader");

        builder.HasOne(x => x.Leader)
            .WithMany(x => x.DepartmentLeaderships)
            .HasForeignKey(x => new { x.OrganizationCode, x.LeaderEmployeeNumber })
            .HasConstraintName("FK_DepartmentLeadership_Leader")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.RoleAssignment)
            .WithOne(x => x.DepartmentLeadershipProjection)
            .HasForeignKey<DepartmentLeadership>(x => new { x.OrganizationCode, x.DepartmentCode, x.LeaderEmployeeNumber, x.RoleCode })
            .HasPrincipalKey<DepartmentRoleAssignment>(x => new { x.OrganizationCode, x.DepartmentCode, x.EmployeeNumber, x.RoleCode })
            .HasConstraintName("FK_DepartmentLeadership_DepartmentRoleAssignment")
            .OnDelete(DeleteBehavior.NoAction);
    }
}

internal sealed class ReportingRelationshipConfiguration : IEntityTypeConfiguration<ReportingRelationship>
{
    public void Configure(EntityTypeBuilder<ReportingRelationship> builder)
    {
        builder.ToTable("ReportingRelationship", "hr", t =>
        {
            t.HasCheckConstraint("CK_ReportingRelationship_Percentage", "ReportingPercentage IS NULL OR ReportingPercentage BETWEEN 0 AND 100");
            t.HasCheckConstraint("CK_ReportingRelationship_Dates", "ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo");
        });

        builder.HasKey(x => new { x.OrganizationCode, x.EmploymentNumber, x.LeaderEmployeeNumber })
            .HasName("PK_ReportingRelationship");

        builder.Property(x => x.OrganizationCode).HasMaxLength(50).IsRequired();
        builder.Property(x => x.EmploymentNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.LeaderEmployeeNumber).HasMaxLength(100).IsRequired();
        builder.Property(x => x.ReportingPercentage).HasPrecision(18, 8);
        builder.Property(x => x.IsInferred).IsRequired();
        builder.Property(x => x.ValidFrom).HasColumnType("datetimeoffset(7)");
        builder.Property(x => x.ValidTo).HasColumnType("datetimeoffset(7)");

        builder.HasIndex(x => new { x.OrganizationCode, x.LeaderEmployeeNumber })
            .HasDatabaseName("IX_ReportingRelationship_Leader");

        builder.HasOne(x => x.Employment)
            .WithMany(x => x.ReportingRelationships)
            .HasForeignKey(x => new { x.OrganizationCode, x.EmploymentNumber })
            .HasPrincipalKey(x => new { x.OrganizationCode, x.EmploymentNumber })
            .HasConstraintName("FK_ReportingRelationship_Employment")
            .OnDelete(DeleteBehavior.NoAction);

        builder.HasOne(x => x.Leader)
            .WithMany(x => x.ReportingRelationships)
            .HasForeignKey(x => new { x.OrganizationCode, x.LeaderEmployeeNumber })
            .HasConstraintName("FK_ReportingRelationship_Leader")
            .OnDelete(DeleteBehavior.NoAction);
    }
}
