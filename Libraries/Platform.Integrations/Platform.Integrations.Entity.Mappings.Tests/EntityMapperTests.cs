using AwesomeAssertions;
using FluentValidation;
using FluentValidation.Results;
using KS_DomainModel.DphOrg;
using Libraries.OpenAPI.Generated.Models;
using NSubstitute;
using Platform.Integrations.Entity.Mappings;
using Xunit;

namespace Platform.Integrations.Entity.Mappings.Tests;

public sealed class EntityMapperFixture
{
    public IValidator<Department> DepartmentValidator { get; } = Substitute.For<IValidator<Department>>();
    public IValidator<DepartmentRoleAssignment> AssignmentValidator { get; } = Substitute.For<IValidator<DepartmentRoleAssignment>>();

    public EntityMapper Mapper { get; }

    public EntityMapperFixture()
    {
        DepartmentValidator
            .Validate(Arg.Any<ValidationContext<Department>>())
            .Returns(new ValidationResult());

        DepartmentValidator
            .Validate(Arg.Any<IValidationContext>())
            .Returns(new ValidationResult());

        AssignmentValidator
            .Validate(Arg.Any<ValidationContext<DepartmentRoleAssignment>>())
            .Returns(new ValidationResult());

        AssignmentValidator
            .Validate(Arg.Any<IValidationContext>())
            .Returns(new ValidationResult());

        Mapper = new EntityMapper(DepartmentValidator, AssignmentValidator);
    }
}

public sealed class EntityMapperTests(EntityMapperFixture fixture) : IClassFixture<EntityMapperFixture>
{
    [Fact]
    public void ToKiotaModel_Department_Maps_Different_Property_Names()
    {
        var source = new Department
        {
            OrganizationCode = "0301",
            DepartmentCode = "D-100",
            ParentDepartmentCode = "D-000",
            Name = "HR"
        };

        var result = fixture.Mapper.ToKiotaModel(source);

        result.AvdelingsId.Should().Be("D-100");
        result.ForeldreId.Should().Be("D-000");
        result.Navn.Should().Be("HR");
    }

    [Fact]
    public void ToKiotaModel_Assignment_Maps_Stilling_With_Role_And_Title()
    {
        var source = new DepartmentRoleAssignment
        {
            OrganizationCode = "0301",
            DepartmentCode = "D-200",
            EmployeeNumber = "E-1",
            RoleCode = "leder",
            Employee = new Employee
            {
                FiksExternalId = "fiks-user-1",
                Employments =
                [
                    new Employment
                    {
                        JobClassification = new JobClassification
                        {
                            Title = "Senior Advisor"
                        }
                    }
                ]
            }
        };

        var result = fixture.Mapper.ToKiotaModel(source);

        result.AvdelingsId.Should().Be("D-200");
        result.BrukerId.Should().Be("fiks-user-1");
        result.Roller.Should().NotBeNull();
        result.Roller.Should().ContainSingle().Which.Should().Be(Rolle.Leder);
        result.Tittel.Should().Be("Senior Advisor");
    }

    [Fact]
    public void ToStillingId_Falls_Back_To_EmployeeNumber_When_FiksExternalId_Missing()
    {
        var source = new DepartmentRoleAssignment
        {
            OrganizationCode = "0301",
            DepartmentCode = "D-300",
            EmployeeNumber = "E-200",
            RoleCode = "rapporter"
        };

        var result = fixture.Mapper.ToStillingId(source);

        result.AvdelingsId.Should().Be("D-300");
        result.BrukerId.Should().Be("E-200");
    }

    [Fact]
    public void ToKiotaModel_Department_Invokes_DepartmentValidator()
    {
        var source = new Department
        {
            OrganizationCode = "0301",
            DepartmentCode = string.Empty,
            Name = "Invalid"
        };

        _ = fixture.Mapper.ToKiotaModel(source);

        fixture.DepartmentValidator.ReceivedCalls().Should().NotBeEmpty();
    }

    [Fact]
    public void ToKiotaModel_Assignment_Invokes_AssignmentValidator()
    {
        var source = new DepartmentRoleAssignment
        {
            OrganizationCode = "0301",
            DepartmentCode = "D-500",
            EmployeeNumber = "E-500",
            RoleCode = string.Empty
        };

        _ = fixture.Mapper.ToKiotaModel(source);

        fixture.AssignmentValidator.ReceivedCalls().Should().NotBeEmpty();
    }
}
