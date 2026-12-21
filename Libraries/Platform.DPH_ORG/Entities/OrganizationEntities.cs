namespace Platform.DPH_ORG.Entities;

public sealed class Organization
{
    public string OrganizationCode { get; set; } = null!;
    public string Name { get; set; } = null!;
    public string? RegistrationNumber { get; set; }

    public ICollection<Department> Departments { get; set; } = new List<Department>();
    public ICollection<Employee> Employees { get; set; } = new List<Employee>();
    public ICollection<EmploymentType> EmploymentTypes { get; set; } = new List<EmploymentType>();
    public ICollection<JobClassification> JobClassifications { get; set; } = new List<JobClassification>();
}

public sealed class Department
{
    public string OrganizationCode { get; set; } = null!;
    public string DepartmentCode { get; set; } = null!;
    public string Name { get; set; } = null!;
    public string? ParentDepartmentCode { get; set; }

    public Organization Organization { get; set; } = null!;
    public Department? ParentDepartment { get; set; }
    public ICollection<Department> ChildDepartments { get; set; } = new List<Department>();
    public ICollection<EmploymentDepartment> EmploymentDepartments { get; set; } = new List<EmploymentDepartment>();
    public ICollection<DepartmentRoleAssignment> RoleAssignments { get; set; } = new List<DepartmentRoleAssignment>();
}

public sealed class Employee
{
    public string OrganizationCode { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;
    public string? FirstName { get; set; }
    public string? LastName { get; set; }
    public string? NationalIdentityNumber { get; set; }
    public string? FiksExternalId { get; set; }

    public Organization Organization { get; set; } = null!;
    public Leader? LeaderProfile { get; set; }
    public ICollection<Position> Positions { get; set; } = new List<Position>();
    public ICollection<Employment> Employments { get; set; } = new List<Employment>();
    public ICollection<DepartmentRoleAssignment> RoleAssignments { get; set; } = new List<DepartmentRoleAssignment>();
}

public sealed class EmploymentType
{
    public string OrganizationCode { get; set; } = null!;
    public string TypeCode { get; set; } = null!;
    public string? Name { get; set; }

    public Organization Organization { get; set; } = null!;
    public ICollection<Employment> Employments { get; set; } = new List<Employment>();
}

public sealed class JobClassification
{
    public string OrganizationCode { get; set; } = null!;
    public string ClassificationCode { get; set; } = null!;
    public string? Title { get; set; }

    public Organization Organization { get; set; } = null!;
    public ICollection<Employment> Employments { get; set; } = new List<Employment>();
}

public sealed class Position
{
    public string OrganizationCode { get; set; } = null!;
    public string PositionNumber { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;

    public Employee Employee { get; set; } = null!;
    public ICollection<Employment> Employments { get; set; } = new List<Employment>();
}

public sealed class Employment
{
    public string EmploymentNumber { get; set; } = null!;
    public string OrganizationCode { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;
    public string? PositionNumber { get; set; }
    public string? EmploymentTypeCode { get; set; }
    public string? ClassificationCode { get; set; }
    public bool? IsPrimaryPosition { get; set; }
    public decimal? EmploymentPercentage { get; set; }
    public DateTimeOffset? ValidFrom { get; set; }
    public DateTimeOffset? ValidTo { get; set; }

    public Employee Employee { get; set; } = null!;
    public Position? Position { get; set; }
    public EmploymentType? EmploymentType { get; set; }
    public JobClassification? JobClassification { get; set; }
    public ICollection<EmploymentDepartment> EmploymentDepartments { get; set; } = new List<EmploymentDepartment>();
    public ICollection<ReportingRelationship> ReportingRelationships { get; set; } = new List<ReportingRelationship>();
}

public sealed class EmploymentDepartment
{
    public string OrganizationCode { get; set; } = null!;
    public string EmploymentNumber { get; set; } = null!;
    public string DepartmentCode { get; set; } = null!;
    public decimal? AllocationPercentage { get; set; }
    public DateTimeOffset? ValidFrom { get; set; }
    public DateTimeOffset? ValidTo { get; set; }

    public Employment Employment { get; set; } = null!;
    public Department Department { get; set; } = null!;
}

public sealed class AssignmentRole
{
    public string RoleCode { get; set; } = null!;
    public string Name { get; set; } = null!;

    public ICollection<DepartmentRoleAssignment> DepartmentRoleAssignments { get; set; } = new List<DepartmentRoleAssignment>();
}

public sealed class DepartmentRoleAssignment
{
    public string OrganizationCode { get; set; } = null!;
    public string DepartmentCode { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;
    public string RoleCode { get; set; } = null!;
    public DateTimeOffset? ValidFrom { get; set; }
    public DateTimeOffset? ValidTo { get; set; }

    public Department Department { get; set; } = null!;
    public Employee Employee { get; set; } = null!;
    public AssignmentRole AssignmentRole { get; set; } = null!;
    public DepartmentEmployee? DepartmentEmployeeProjection { get; set; }
    public DepartmentLeadership? DepartmentLeadershipProjection { get; set; }
}

public sealed class Leader
{
    public string OrganizationCode { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;

    public Employee Employee { get; set; } = null!;
    public ICollection<DepartmentLeadership> DepartmentLeaderships { get; set; } = new List<DepartmentLeadership>();
    public ICollection<ReportingRelationship> ReportingRelationships { get; set; } = new List<ReportingRelationship>();
}

public sealed class DepartmentEmployee
{
    public string OrganizationCode { get; set; } = null!;
    public string DepartmentCode { get; set; } = null!;
    public string EmployeeNumber { get; set; } = null!;
    public string RoleCode { get; set; } = "Member";

    public DepartmentRoleAssignment RoleAssignment { get; set; } = null!;
}

public sealed class DepartmentLeadership
{
    public string OrganizationCode { get; set; } = null!;
    public string DepartmentCode { get; set; } = null!;
    public string LeaderEmployeeNumber { get; set; } = null!;
    public string RoleCode { get; set; } = null!;

    public Leader Leader { get; set; } = null!;
    public DepartmentRoleAssignment RoleAssignment { get; set; } = null!;
}

public sealed class ReportingRelationship
{
    public string OrganizationCode { get; set; } = null!;
    public string EmploymentNumber { get; set; } = null!;
    public string LeaderEmployeeNumber { get; set; } = null!;
    public decimal? ReportingPercentage { get; set; }
    public bool IsInferred { get; set; }
    public DateTimeOffset? ValidFrom { get; set; }
    public DateTimeOffset? ValidTo { get; set; }

    public Employment Employment { get; set; } = null!;
    public Leader Leader { get; set; } = null!;
}
