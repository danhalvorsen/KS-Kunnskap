# **Organisasjonsdatabase**

## **Krav og domenemodell**

| Krav                                                 | Modellering                                   |
| ---------------------------------------------------- | --------------------------------------------- |
| En leder kan ha flere ansatte                        | `ReportingRelationship`                       |
| En ansatt kan ha flere ledere                        | `Employment` → `ReportingRelationship`        |
| En ansatt kan ha flere stillingsbrøker               | `Employment.EmploymentPercentage`             |
| En avdeling kan ha flere ansatte                     | `Employment` → `EmploymentDepartment`         |
| En leder kan lede flere avdelinger                   | `DepartmentRoleAssignment`                    |
| En avdeling kan ha null eller flere ledere           | `DepartmentRoleAssignment`                    |
| En avdeling kan ha leder og stedfortreder            | `DepartmentRoleAssignment` → `AssignmentRole` |
| En avdeling har en avdelingskode                     | `Department.DepartmentCode`                   |
| En ansatt kan ha flere ansettelsestyper              | `Employment` → `EmploymentType`               |
| En ansatt kan tilhøre flere avdelinger               | `EmploymentDepartment`                        |
| En ansatt kan ha flere stillinger                    | `Employment` → `Position`                     |
| En stilling kan ha en stillingsklassifikasjon        | `Position` → `JobClassification`              |
| Avdelinger kan inngå i et hierarki                   | `Department.ParentDepartmentCode`             |
| Et arbeidsforhold har et unikt arbeidsforholdsnummer | `Employment.EmploymentNumber` (PK)            |
| Et arbeidsforhold har en gyldighetsperiode           | `Employment.ValidFrom`, `Employment.ValidTo`  |
| En ansatt kan inneha flere organisatoriske roller    | `DepartmentRoleAssignment` → `AssignmentRole` |

## **Modelleringsprinsipper**

- `Employee` er eneste sannhetskilde for ansattinformasjon.
- `EmploymentDepartment` er eneste sannhetskilde for avdelingstilhørighet gjennom arbeidsforhold.
- `DepartmentRoleAssignment` representerer organisatoriske roller og lederansvar.
- `ReportingRelationship` representerer rapporteringsforhold.
- `Leader`, `DepartmentLeadership` og `DepartmentEmployee` er avledede views, ikke selvstendige persistente entiteter.
- Sammensatte fremmednøkler sikrer korrekt organisasjonstilhørighet.
- DPH-spesifikke koder og identifikatorer håndteres gjennom mapping.

## **Uavklarte forretningsregler**

- Mapping av stedfortrederrollen fra DPH.
- Bekreftelse av direkte rapporteringsforhold.
- Historikk og gyldighetsperioder for organisatoriske tilknytninger og rolletildelinger.
- Tilgangsstyring for fødselsnummer.

## Entiteter og relasjoner

```mermaid
erDiagram
    Organization ||--o{ Department : contains
    Organization ||--o{ Employee : employs
    Organization ||--o{ Position : defines
    Organization ||--o{ EmploymentType : defines
    Organization ||--o{ JobClassification : defines

    Department o|--o{ Department : parent_of

    Employee ||--o{ Employment : holds
    Position o|--o{ Employment : occupied_by
    EmploymentType o|--o{ Employment : classifies
    JobClassification o|--o{ Position : classifies

    Employment ||--o{ EmploymentDepartment : assigned_to
    Department ||--o{ EmploymentDepartment : receives

    Employee ||--o{ DepartmentRoleAssignment : holds
    Department ||--o{ DepartmentRoleAssignment : has
    AssignmentRole ||--o{ DepartmentRoleAssignment : defines

    Employment ||--o{ ReportingRelationship : reports_through
    Employee ||--o{ ReportingRelationship : supervises

    Organization {
        string OrganizationCode PK
        string Name
        string RegistrationNumber
    }

    Department {
        string OrganizationCode PK,FK
        string DepartmentCode PK
        string Name
        string ParentDepartmentCode FK
    }

    Employee {
        string OrganizationCode PK,FK
        string EmployeeNumber PK
        string FirstName
        string LastName
        string NationalIdentityNumber
        string FiksExternalId
    }

    Employment {
        int EmploymentNumber PK
        string OrganizationCode FK
        string EmployeeNumber FK
        string PositionNumber FK
        string EmploymentTypeCode FK
        decimal EmploymentPercentage
        boolean IsPrimaryPosition
        datetime ValidFrom
        datetime ValidTo
    }

    EmploymentType {
        string OrganizationCode PK,FK
        string TypeCode PK
        string Name
    }

    Position {
        string OrganizationCode PK,FK
        string PositionNumber PK
        string ClassificationCode FK
    }

    JobClassification {
        string OrganizationCode PK,FK
        string ClassificationCode PK
        string Title
    }

    EmploymentDepartment {
        string OrganizationCode PK,FK
        int EmploymentNumber PK,FK
        string DepartmentCode PK,FK
    }

    AssignmentRole {
        string RoleCode PK
        string Name
    }

    DepartmentRoleAssignment {
        string OrganizationCode PK,FK
        string DepartmentCode PK,FK
        string EmployeeNumber PK,FK
        string RoleCode PK,FK
    }

    ReportingRelationship {
        string OrganizationCode PK,FK
        int EmploymentNumber PK,FK
        string LeaderEmployeeNumber PK,FK
        decimal ReportingPercentage
        boolean IsInferred
    }
```
