using Platform.Organization.Domain;

namespace KS_Kunnskap.Organization;

internal sealed class ConsoleOrganizationWriter : IOrganizationWriter
{
    public void Write(Platform.Organization.Domain.Organization organization)
    {
        ArgumentNullException.ThrowIfNull(organization);

        var departmentCount = 0;
        var membershipCount = 0;

        Console.WriteLine("Organization:");

        foreach (var department in organization.Departments)
        {
            WriteDepartment(department, depth: 0, ref departmentCount, ref membershipCount);
        }

        Console.WriteLine($"Root departments: {organization.Departments.Length}");
        Console.WriteLine($"Total departments: {departmentCount}");
        Console.WriteLine($"Total department memberships: {membershipCount}");
    }

    private static void WriteDepartment(
        Department department,
        int depth,
        ref int departmentCount,
        ref int membershipCount)
    {
        departmentCount++;
        membershipCount += department.Employees.Length;

        var indentation = new string(' ', depth * 2);
        Console.WriteLine($"{indentation}- {department.Name} ({department.Id})");

        foreach (var employee in department.Employees)
        {
            var displayName = employee.DisplayName ?? employee.UserId;
            var title = string.IsNullOrWhiteSpace(employee.Title)
                ? string.Empty
                : $", {employee.Title}";
            Console.WriteLine($"{indentation}  * {displayName} [{employee.UserId}]{title}");
        }

        foreach (var child in department.Departments)
        {
            WriteDepartment(child, depth + 1, ref departmentCount, ref membershipCount);
        }
    }
}
