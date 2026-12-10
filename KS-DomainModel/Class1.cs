using System;
using System.Collections.Generic;
using System.Collections.Immutable;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace Platform.Organization.Domain;

public sealed class Organization
{
    public Organization(IEnumerable<Department> departments)
    {
        ArgumentNullException.ThrowIfNull(departments);

        Departments = departments.ToImmutableArray();

        ValidateHierarchy();
    }

    public ImmutableArray<Department> Departments { get; }

    private void ValidateHierarchy()
    {
        var identifiers = new HashSet<string>(StringComparer.Ordinal);
        var pending = new Stack<Department>(Departments);

        while (pending.TryPop(out var department))
        {
            ArgumentNullException.ThrowIfNull(department);

            if (!identifiers.Add(department.Id))
            {
                throw new ArgumentException(
                    $"Duplicate department identifier '{department.Id}'.");
            }

            foreach (var child in department.Departments)
            {
                pending.Push(child);
            }
        }
    }
}

public sealed class Department
{
    public Department(
        string id,
        string name,
        IEnumerable<Department> departments,
        IEnumerable<DepartmentEmployee> employees)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(id);
        ArgumentException.ThrowIfNullOrWhiteSpace(name);
        ArgumentNullException.ThrowIfNull(departments);
        ArgumentNullException.ThrowIfNull(employees);

        Id = id;
        Name = name;
        Departments = departments.ToImmutableArray();
        Employees = employees.ToImmutableArray();

        ValidateDepartments();
        ValidateEmployees();
    }

    public string Id { get; }

    public string Name { get; }

    public ImmutableArray<Department> Departments { get; }

    public ImmutableArray<DepartmentEmployee> Employees { get; }

    private void ValidateDepartments()
    {
        foreach (var department in Departments)
        {
            ArgumentNullException.ThrowIfNull(department);
        }
    }

    private void ValidateEmployees()
    {
        var identifiers = new HashSet<string>(StringComparer.Ordinal);

        foreach (var employee in Employees)
        {
            ArgumentNullException.ThrowIfNull(employee);

            if (!identifiers.Add(employee.UserId))
            {
                throw new ArgumentException(
                    $"Duplicate user '{employee.UserId}' " +
                    $"in department '{Id}'.");
            }
        }
    }
}

public sealed class DepartmentEmployee
{
    public DepartmentEmployee(
        string userId,
        string? displayName,
        string? title,
        IEnumerable<OrganizationRole> roles)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(userId);
        ArgumentNullException.ThrowIfNull(roles);

        UserId = userId;
        DisplayName = displayName;
        Title = title;
        Roles = roles.Distinct().ToImmutableArray();

        ValidateRoles();
    }

    public string UserId { get; }

    public string? DisplayName { get; }

    public string? Title { get; }

    public ImmutableArray<OrganizationRole> Roles { get; }

    private void ValidateRoles()
    {
        foreach (var role in Roles)
        {
            if (!Enum.IsDefined(role))
            {
                throw new ArgumentOutOfRangeException(
                    nameof(Roles),
                    role,
                    "Invalid organization role.");
            }
        }
    }
}

public enum OrganizationRole
{
    Reports = 1,
    Manager = 2,
    SubjectLead = 3,
    ContentProducer = 4,
    Lecturer = 5
}

public interface IOrganizationReader
{
    Task<Organization> ReadAsync(
        CancellationToken cancellationToken);
}