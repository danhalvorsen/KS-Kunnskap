/*
  Consolidated Organization live HR model: scope Stavanger kommune (101).

  Run the whole file in a SQL Server query editor with GO support.
  No changes or writes to DPH. No HR tables, no data copy, no Agent job.
  Requires existing Organization database, SQL Server 2017+ (TRIM).
  All new/revised views are deployed in one transaction, and their
  actual rows (not just counts) are returned at the end.

  Replaces the earlier hr.Organization, hr.Employee, hr.Position,
  hr.Employment and hr.EmploymentType contracts. Old configuration-dependent
  views (particularly hr.ReportingRelationship and validation.MappingIssues)
  are not part of this revision and must not be used until migrated.
  No deputy role or national identity values are inferred.
*/
USE [Organization];
GO

IF DB_NAME() <> N'Organization'
    THROW 51000, 'Unexpected database context.', 1;
IF DB_ID(N'DPH') IS NULL
    THROW 51000, 'DPH source database not visible.', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, 'Run outside an existing transaction.', 1;

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF SCHEMA_ID(N'hr') IS NULL
        EXEC(N'CREATE SCHEMA hr AUTHORIZATION dbo;');

    -- 1. Organization
    EXEC(N'CREATE OR ALTER VIEW hr.Organization
AS
SELECT
    CONVERT(nvarchar(50), companyId) COLLATE DATABASE_DEFAULT AS OrganizationCode,
    companyName COLLATE DATABASE_DEFAULT AS Name,
    companyRegistrationNumber COLLATE DATABASE_DEFAULT AS RegistrationNumber
FROM DPH.dbo.ERP_Companies
WHERE companyId = ''101'';');

    -- 2. Department
    EXEC(N'CREATE OR ALTER VIEW hr.Department
AS
SELECT DISTINCT
    o.OrganizationCode,
    TRIM(d.org_enhet) COLLATE DATABASE_DEFAULT AS DepartmentCode,
    TRIM(d.org_enhet_navn) COLLATE DATABASE_DEFAULT AS Name,
    NULLIF(TRIM(d.overordnet_org_enhet), '''') COLLATE DATABASE_DEFAULT AS ParentDepartmentCode
FROM hr.Organization o
JOIN DPH.dbo.Generated_ska100_bht_org d
    ON d.client COLLATE DATABASE_DEFAULT = o.OrganizationCode
WHERE NULLIF(TRIM(d.org_enhet), '''') IS NOT NULL;');

    -- 3. Employee
    EXEC(N'CREATE OR ALTER VIEW hr.Employee
AS
SELECT
    o.OrganizationCode,
    e.personId COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    e.firstName COLLATE DATABASE_DEFAULT AS FirstName,
    e.surname COLLATE DATABASE_DEFAULT AS LastName,
    CAST(NULL AS varchar(15)) AS NationalIdentityNumber,
    CAST(NULL AS nvarchar(256)) AS FiksExternalId
FROM hr.Organization o
JOIN DPH.dbo.ERP_Employees e
    ON e.companyId COLLATE DATABASE_DEFAULT = o.OrganizationCode;');

    -- 4. EmploymentType
    EXEC(N'CREATE OR ALTER VIEW hr.EmploymentType
AS
-- Use the DPH code catalogue, not invented labels. A conflicting name is unresolved.
WITH candidates AS
(
    SELECT DISTINCT
        o.OrganizationCode,
        CONVERT(nvarchar(50), TRIM(a.attributeValue)) COLLATE DATABASE_DEFAULT AS TypeCode,
        NULLIF(TRIM(a.description), '''') COLLATE DATABASE_DEFAULT AS Name
    FROM hr.Organization o
    JOIN DPH.dbo.ERP_Attributes a
        ON a.companyId COLLATE DATABASE_DEFAULT = o.OrganizationCode
    WHERE a.attributeName = ''ANSTYPE''
      AND NULLIF(TRIM(a.attributeValue), '''') IS NOT NULL
      AND LEN(TRIM(a.attributeValue)) <= 50
)
SELECT OrganizationCode, TypeCode,
    CASE WHEN COUNT(DISTINCT Name) = 1 THEN MAX(Name) END AS Name
FROM candidates
GROUP BY OrganizationCode, TypeCode;');

    -- 5. Employment
    EXEC(N'CREATE OR ALTER VIEW hr.Employment
AS
-- ID is the observed DPH record key (stability across source refreshes is unverified).
-- DateStatus is not an authoritative HR lifecycle status. Do not infer suspension from N.
SELECT
    o.OrganizationCode,
    e.ID AS EmploymentId,
    e.employmentId AS EmploymentNumber,
    e.personId COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    NULLIF(TRIM(e.positionId), '''') COLLATE DATABASE_DEFAULT AS PositionNumber,
    NULLIF(TRIM(e.employmentType), '''') COLLATE DATABASE_DEFAULT AS EmploymentTypeCode,
    e.isMainPosition AS IsPrimaryPosition,
    e.allocationPercentage AS EmploymentPercentage,
    e.employmentStartDate AS ValidFrom,
    e.employmentEndDate AS ValidTo,
    CASE
        WHEN e.employmentStartDate IS NOT NULL AND e.employmentEndDate < e.employmentStartDate
            THEN ''Unknown''
        WHEN e.employmentEndDate < SYSDATETIMEOFFSET() THEN ''Past''
        WHEN e.employmentStartDate > SYSDATETIMEOFFSET() THEN ''Future''
        WHEN e.employmentStartDate <= SYSDATETIMEOFFSET() THEN ''WithinDateRange''
        ELSE ''Unknown''
    END AS DateStatus
FROM hr.Organization o
JOIN DPH.dbo.ERP_Employments e
    ON e.companyId COLLATE DATABASE_DEFAULT = o.OrganizationCode;');

    -- 6. EmploymentDepartment
    EXEC(N'CREATE OR ALTER VIEW hr.EmploymentDepartment
AS
-- The M0 relation belongs to an employment. Exact source key join includes position.
-- We preserve multiple current unit associations; no arbitrary TOP 1.
SELECT DISTINCT
    e.OrganizationCode,
    e.EmploymentId,
    d.DepartmentCode
FROM hr.Employment e
JOIN DPH.dbo.ERP_Employments_Relations r
    ON r.companyId COLLATE DATABASE_DEFAULT = e.OrganizationCode
    AND r.personId COLLATE DATABASE_DEFAULT = e.EmployeeNumber
    AND r.employmentId = e.EmploymentNumber
    AND (
        NULLIF(TRIM(r.positionId), '''') COLLATE DATABASE_DEFAULT = e.PositionNumber
        OR (NULLIF(TRIM(r.positionId), '''') IS NULL AND e.PositionNumber IS NULL)
    )
JOIN hr.Department d
    ON d.OrganizationCode = e.OrganizationCode
    AND TRIM(r.dimValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeId = ''M0''
    AND (r.relationDateFrom IS NULL OR r.relationDateFrom <= SYSDATETIMEOFFSET())
    AND (r.relationDateTo IS NULL OR r.relationDateTo > SYSDATETIMEOFFSET());');

    -- 7. Position
    EXEC(N'CREATE OR ALTER VIEW hr.Position
AS
-- A position number is a candidate company-scoped key. Do not pick a conflicting
-- department or classification arbitrarily. Only date-current employments determine
-- the current department; historical positions can have no current department.
WITH candidates AS
(
    SELECT
        e.OrganizationCode,
        e.PositionNumber,
        CASE WHEN e.DateStatus = ''WithinDateRange'' THEN ed.DepartmentCode END AS DepartmentCode,
        NULLIF(TRIM(src.positionCodeId), '''') COLLATE DATABASE_DEFAULT AS ClassificationCode
    FROM hr.Employment e
    JOIN DPH.dbo.ERP_Employments src
        ON src.companyId COLLATE DATABASE_DEFAULT = e.OrganizationCode
        AND src.ID = e.EmploymentId
    LEFT JOIN hr.EmploymentDepartment ed
        ON ed.OrganizationCode = e.OrganizationCode
        AND ed.EmploymentId = e.EmploymentId
    WHERE e.PositionNumber IS NOT NULL
)
SELECT
    OrganizationCode,
    PositionNumber,
    CASE WHEN COUNT(DISTINCT DepartmentCode) = 1 THEN MAX(DepartmentCode) END AS DepartmentCode,
    CASE WHEN COUNT(DISTINCT ClassificationCode) = 1 THEN MAX(ClassificationCode) END AS ClassificationCode
FROM candidates
GROUP BY OrganizationCode, PositionNumber;');

    -- 8. DepartmentLeadership
    EXEC(N'CREATE OR ALTER VIEW hr.DepartmentLeadership
AS
SELECT DISTINCT
    d.OrganizationCode,
    d.DepartmentCode,
    TRIM(r.relationValue) COLLATE DATABASE_DEFAULT AS LeaderEmployeeNumber
FROM hr.Department d
JOIN DPH.dbo.ERP_Attribute_Relations r
    ON r.companyId COLLATE DATABASE_DEFAULT = d.OrganizationCode
    AND TRIM(r.attributeValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeName = ''ORGENHET''
    AND r.relatedAttributeName = ''RESSNR''
    AND r.relationValueStatus = ''N''
    AND NULLIF(TRIM(r.relationValue), '''') IS NOT NULL
    AND r.relationDateFrom <= SYSDATETIMEOFFSET()
    AND (r.relationDateTo IS NULL OR r.relationDateTo > SYSDATETIMEOFFSET());');

    -- 9. DepartmentEmployee
    EXEC(N'CREATE OR ALTER VIEW hr.DepartmentEmployee
AS
-- Derived from the employment relationship; no repeated raw DPH join.
SELECT DISTINCT
    ed.OrganizationCode,
    ed.DepartmentCode,
    emp.EmployeeNumber
FROM hr.EmploymentDepartment ed
JOIN hr.Employment e
    ON e.OrganizationCode = ed.OrganizationCode
    AND e.EmploymentId = ed.EmploymentId
JOIN hr.Employee emp
    ON emp.OrganizationCode = e.OrganizationCode
    AND emp.EmployeeNumber = e.EmployeeNumber
WHERE e.DateStatus = ''WithinDateRange'';');

    -- 10. AssignmentRole
    EXEC(N'CREATE OR ALTER VIEW hr.AssignmentRole
AS
SELECT RoleCode, Name
FROM (VALUES
    (''Member'', ''Department member''),
    (''Leader'', ''Department leader'')
) AS Roles(RoleCode, Name);');

    -- 11. DepartmentRoleAssignment
    EXEC(N'CREATE OR ALTER VIEW hr.DepartmentRoleAssignment
AS
SELECT OrganizationCode, DepartmentCode, EmployeeNumber, ''Member'' AS RoleCode
FROM hr.DepartmentEmployee
UNION ALL
SELECT dl.OrganizationCode, dl.DepartmentCode, e.EmployeeNumber, ''Leader'' AS RoleCode
FROM hr.DepartmentLeadership dl
JOIN hr.Employee e
    ON e.OrganizationCode = dl.OrganizationCode
    AND e.EmployeeNumber = dl.LeaderEmployeeNumber;');

    -- 12. Leader
    EXEC(N'CREATE OR ALTER VIEW hr.Leader
AS
SELECT e.OrganizationCode, e.EmployeeNumber
FROM hr.Employee e
WHERE EXISTS
(
    SELECT 1 FROM hr.DepartmentRoleAssignment ra
    WHERE ra.OrganizationCode = e.OrganizationCode
        AND ra.EmployeeNumber = e.EmployeeNumber
        AND ra.RoleCode = ''Leader''
);');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Data: one result set per view. Employee names remain local; do not share raw dumps.
EXEC(N'
SELECT * FROM hr.Organization;
SELECT * FROM hr.Department;
SELECT * FROM hr.Employee;
SELECT * FROM hr.Leader;
SELECT * FROM hr.DepartmentLeadership;
SELECT * FROM hr.DepartmentEmployee;
SELECT * FROM hr.AssignmentRole;
SELECT * FROM hr.DepartmentRoleAssignment;
SELECT * FROM hr.Employment;
SELECT * FROM hr.EmploymentType;
SELECT * FROM hr.Position;
SELECT * FROM hr.EmploymentDepartment;

-- Aggregate data-quality checks. No employee identifiers in this result.
SELECT ''EmploymentMissingEmployee'' AS Issue, COUNT_BIG(*) AS AffectedRows
FROM hr.Employment e
WHERE NOT EXISTS (SELECT 1 FROM hr.Employee emp
    WHERE emp.OrganizationCode=e.OrganizationCode AND emp.EmployeeNumber=e.EmployeeNumber)

UNION ALL
SELECT ''EmploymentTypeMissingOrAmbiguous'', COUNT_BIG(*)
FROM hr.Employment e
LEFT JOIN hr.EmploymentType t
    ON t.OrganizationCode=e.OrganizationCode AND t.TypeCode=e.EmploymentTypeCode
WHERE t.TypeCode IS NULL OR t.Name IS NULL

UNION ALL
SELECT ''CurrentEmploymentWithoutDepartment'', COUNT_BIG(*)
FROM hr.Employment e
WHERE e.DateStatus=''WithinDateRange''
    AND NOT EXISTS (SELECT 1 FROM hr.EmploymentDepartment ed
        WHERE ed.OrganizationCode=e.OrganizationCode AND ed.EmploymentId=e.EmploymentId)

UNION ALL
SELECT ''PositionWithoutUnambiguousDepartment'', COUNT_BIG(*)
FROM hr.Position WHERE DepartmentCode IS NULL

UNION ALL
SELECT ''PositionWithoutUnambiguousClassification'', COUNT_BIG(*)
FROM hr.Position WHERE ClassificationCode IS NULL

UNION ALL
SELECT ''UnresolvedLeaderEmployee'', COUNT_BIG(*)
FROM hr.DepartmentLeadership dl
WHERE NOT EXISTS (SELECT 1 FROM hr.Employee e
    WHERE e.OrganizationCode=dl.OrganizationCode AND e.EmployeeNumber=dl.LeaderEmployeeNumber)

UNION ALL
SELECT ''DepartmentWithoutLeader'', COUNT_BIG(*)
FROM hr.Department d
WHERE NOT EXISTS (SELECT 1 FROM hr.DepartmentRoleAssignment r
    WHERE r.OrganizationCode=d.OrganizationCode AND r.DepartmentCode=d.DepartmentCode
        AND r.RoleCode=''Leader'');
');
GO
