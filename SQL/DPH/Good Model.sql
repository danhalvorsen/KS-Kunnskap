USE [Organization];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    IF SCHEMA_ID(N'hr') IS NULL
        EXEC(N'CREATE SCHEMA hr AUTHORIZATION dbo;');

    -- =====================================================
    -- 1. Organization
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.Organization
    AS
    SELECT
        companyId AS OrganizationCode,
        companyName AS Name,
        companyRegistrationNumber AS RegistrationNumber
    FROM DPH.dbo.ERP_Companies
    WHERE companyId = ''101'';
    ');

    -- =====================================================
    -- 2. Department
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.Department
    AS
    SELECT DISTINCT
        client AS OrganizationCode,
        TRIM(org_enhet) AS DepartmentCode,
        TRIM(org_enhet_navn) AS Name,
        NULLIF(TRIM(overordnet_org_enhet), '''')
            AS ParentDepartmentCode
    FROM DPH.dbo.Generated_ska100_bht_org
    WHERE client = ''101''
        AND NULLIF(TRIM(org_enhet), '''') IS NOT NULL;
    ');

    -- =====================================================
    -- 3. Employee
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.Employee
    AS
    SELECT
        companyId AS OrganizationCode,
        personId AS EmployeeNumber,
        firstName AS FirstName,
        surname AS LastName,
        CAST(NULL AS varchar(15)) AS NationalIdentityNumber,
        CAST(NULL AS nvarchar(256)) AS FiksExternalId
    FROM DPH.dbo.ERP_Employees
    WHERE companyId = ''101'';
    ');

    -- =====================================================
    -- 4. DepartmentLeadership
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.DepartmentLeadership
    AS
    SELECT DISTINCT
        d.OrganizationCode,
        d.DepartmentCode,
        TRIM(r.relationValue) AS LeaderEmployeeNumber
    FROM hr.Department d
    JOIN DPH.dbo.ERP_Attribute_Relations r
        ON r.companyId = d.OrganizationCode
        AND TRIM(r.attributeValue) = d.DepartmentCode
    WHERE r.attributeName = ''ORGENHET''
        AND r.relatedAttributeName = ''RESSNR''
        AND r.relationValueStatus = ''N''
        AND NULLIF(TRIM(r.relationValue), '''') IS NOT NULL
        AND r.relationDateFrom <= SYSDATETIMEOFFSET()
        AND (
            r.relationDateTo IS NULL
            OR r.relationDateTo > SYSDATETIMEOFFSET()
        );
    ');

    -- =====================================================
    -- 5. DepartmentEmployee
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.DepartmentEmployee
    AS
    SELECT DISTINCT
        d.OrganizationCode,
        d.DepartmentCode,
        emp.EmployeeNumber
    FROM hr.Department d
    JOIN DPH.dbo.ERP_Employments_Relations r
        ON r.companyId = d.OrganizationCode
        AND TRIM(r.dimValue) = d.DepartmentCode
    JOIN DPH.dbo.ERP_Employments e
        ON e.companyId = r.companyId
        AND e.personId = r.personId
        AND e.employmentId = r.employmentId
        AND (
            e.positionId = r.positionId
            OR (
                e.positionId IS NULL
                AND r.positionId IS NULL
            )
        )
    JOIN hr.Employee emp
        ON emp.OrganizationCode = e.companyId
        AND emp.EmployeeNumber = e.personId
    WHERE r.attributeId = ''M0''
        AND e.employmentStartDate <= SYSDATETIMEOFFSET()
        AND (
            e.employmentEndDate IS NULL
            OR e.employmentEndDate >= SYSDATETIMEOFFSET()
        )
        AND (
            r.relationDateFrom IS NULL
            OR r.relationDateFrom <= SYSDATETIMEOFFSET()
        )
        AND (
            r.relationDateTo IS NULL
            OR r.relationDateTo > SYSDATETIMEOFFSET()
        );
    ');

    -- =====================================================
    -- 6. AssignmentRole
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.AssignmentRole
    AS
    SELECT RoleCode, Name
    FROM (VALUES
        (''Member'', ''Department member''),
        (''Leader'', ''Department leader'')
    ) AS Roles(RoleCode, Name);
    ');

    -- =====================================================
    -- 7. DepartmentRoleAssignment
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.DepartmentRoleAssignment
    AS
    SELECT
        OrganizationCode,
        DepartmentCode,
        EmployeeNumber,
        ''Member'' AS RoleCode
    FROM hr.DepartmentEmployee

    UNION ALL

    SELECT
        dl.OrganizationCode,
        dl.DepartmentCode,
        e.EmployeeNumber,
        ''Leader'' AS RoleCode
    FROM hr.DepartmentLeadership dl
    JOIN hr.Employee e
        ON e.OrganizationCode = dl.OrganizationCode
        AND e.EmployeeNumber = dl.LeaderEmployeeNumber;
    ');

    -- =====================================================
    -- 8. Leader (derived role)
    -- =====================================================

    EXEC(N'
    CREATE OR ALTER VIEW hr.Leader
    AS
    SELECT
        e.OrganizationCode,
        e.EmployeeNumber
    FROM hr.Employee e
    WHERE EXISTS
    (
        SELECT 1
        FROM hr.DepartmentRoleAssignment ra
        WHERE ra.OrganizationCode = e.OrganizationCode
            AND ra.EmployeeNumber = e.EmployeeNumber
            AND ra.RoleCode = ''Leader''
    );
    ');

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH

    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;

-- =====================================================
-- ACTUAL DATA
-- =====================================================

SELECT * FROM hr.Organization;
SELECT * FROM hr.Department;
SELECT * FROM hr.Employee;
SELECT * FROM hr.Leader;
SELECT * FROM hr.DepartmentLeadership;
SELECT * FROM hr.DepartmentEmployee;
SELECT * FROM hr.AssignmentRole;
SELECT * FROM hr.DepartmentRoleAssignment;