/*
  DPH_ORG — physical HR database schema (SQL Server).
  Run the complete file in the Visual Studio T-SQL editor.
  No changes to DPH. No views. No existing tables are overwritten.
  This is schema creation only; data mapping and nightly synchronization
  are a separate deployment once source columns and semantics are verified.

  DepartmentRoleAssignment is the canonical department-role relation.
  Leader, DepartmentEmployee and DepartmentLeadership are physical
  projections requested for the read model. Their completeness must be
  validated and maintained atomically by the future synchronization.
*/

USE [master];
GO

IF DB_ID(N'DPH_ORG') IS NULL
    EXEC(N'CREATE DATABASE [DPH_ORG];');
GO

USE [DPH_ORG];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_NAME() <> N'DPH_ORG'
    THROW 51000, 'Incorrect database context. No schema changes made.', 1;

IF @@TRANCOUNT <> 0
    THROW 51000, 'Run outside an existing transaction.', 1;

-- Never overwrite or merge an existing HR schema automatically.
IF EXISTS
(
    SELECT 1
    FROM sys.objects AS o
    JOIN sys.schemas AS s ON s.schema_id = o.schema_id
    WHERE s.name = N'hr' AND o.is_ms_shipped = 0
)
    THROW 51000, 'HR objects already exist. Use a reviewed migration instead.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF SCHEMA_ID(N'hr') IS NULL
        EXEC(N'CREATE SCHEMA [hr] AUTHORIZATION [dbo];');

    CREATE TABLE hr.Organization
    (
        OrganizationCode nvarchar(50) NOT NULL,
        Name nvarchar(255) NOT NULL,
        RegistrationNumber nvarchar(50) NULL,
        CONSTRAINT PK_Organization PRIMARY KEY (OrganizationCode),
        CONSTRAINT CK_Organization_Code CHECK (LEN(TRIM(OrganizationCode)) > 0)
    );

    CREATE TABLE hr.Department
    (
        OrganizationCode nvarchar(50) NOT NULL,
        DepartmentCode nvarchar(100) NOT NULL,
        Name nvarchar(255) NOT NULL,
        ParentDepartmentCode nvarchar(100) NULL,
        CONSTRAINT PK_Department PRIMARY KEY (OrganizationCode, DepartmentCode),
        CONSTRAINT FK_Department_Organization FOREIGN KEY (OrganizationCode)
            REFERENCES hr.Organization (OrganizationCode),
        CONSTRAINT FK_Department_ParentDepartment FOREIGN KEY (OrganizationCode, ParentDepartmentCode)
            REFERENCES hr.Department (OrganizationCode, DepartmentCode),
        CONSTRAINT CK_Department_Code CHECK (LEN(TRIM(DepartmentCode)) > 0),
        CONSTRAINT CK_Department_NotOwnParent CHECK
            (ParentDepartmentCode IS NULL OR DepartmentCode <> ParentDepartmentCode)
    );

    CREATE TABLE hr.Employee
    (
        OrganizationCode nvarchar(50) NOT NULL,
        EmployeeNumber nvarchar(100) NOT NULL,
        FirstName nvarchar(255) NULL,
        LastName nvarchar(255) NULL,
        NationalIdentityNumber varchar(11) NULL,
        FiksExternalId nvarchar(256) NULL,
        CONSTRAINT PK_Employee PRIMARY KEY (OrganizationCode, EmployeeNumber),
        CONSTRAINT FK_Employee_Organization FOREIGN KEY (OrganizationCode)
            REFERENCES hr.Organization (OrganizationCode),
        CONSTRAINT CK_Employee_Number CHECK (LEN(TRIM(EmployeeNumber)) > 0),
        -- Format check only; not identity validation.
        CONSTRAINT CK_Employee_NationalIdentityNumber CHECK
            (NationalIdentityNumber IS NULL OR
             (DATALENGTH(NationalIdentityNumber) = 11 AND
              NationalIdentityNumber COLLATE Latin1_General_100_BIN2 NOT LIKE '%[^0-9]%'))
    );

    CREATE TABLE hr.EmploymentType
    (
        OrganizationCode nvarchar(50) NOT NULL,
        TypeCode nvarchar(50) NOT NULL,
        Name nvarchar(255) NULL,
        CONSTRAINT PK_EmploymentType PRIMARY KEY (OrganizationCode, TypeCode),
        CONSTRAINT FK_EmploymentType_Organization FOREIGN KEY (OrganizationCode)
            REFERENCES hr.Organization (OrganizationCode),
        CONSTRAINT CK_EmploymentType_Code CHECK (LEN(TRIM(TypeCode)) > 0)
    );

    CREATE TABLE hr.JobClassification
    (
        OrganizationCode nvarchar(50) NOT NULL,
        ClassificationCode nvarchar(100) NOT NULL,
        Title nvarchar(255) NULL,
        CONSTRAINT PK_JobClassification PRIMARY KEY (OrganizationCode, ClassificationCode),
        CONSTRAINT FK_JobClassification_Organization FOREIGN KEY (OrganizationCode)
            REFERENCES hr.Organization (OrganizationCode),
        CONSTRAINT CK_JobClassification_Code CHECK (LEN(TRIM(ClassificationCode)) > 0)
    );

    CREATE TABLE hr.Position
    (
        OrganizationCode nvarchar(50) NOT NULL,
        PositionNumber nvarchar(100) NOT NULL,
        ClassificationCode nvarchar(100) NULL,
        CONSTRAINT PK_Position PRIMARY KEY (OrganizationCode, PositionNumber),
        CONSTRAINT FK_Position_Organization FOREIGN KEY (OrganizationCode)
            REFERENCES hr.Organization (OrganizationCode),
        CONSTRAINT FK_Position_JobClassification FOREIGN KEY (OrganizationCode, ClassificationCode)
            REFERENCES hr.JobClassification (OrganizationCode, ClassificationCode),
        CONSTRAINT CK_Position_Number CHECK (LEN(TRIM(PositionNumber)) > 0)
    );

    CREATE TABLE hr.Employment
    (
        EmploymentNumber nvarchar(100) NOT NULL,
        OrganizationCode nvarchar(50) NOT NULL,
        EmployeeNumber nvarchar(100) NOT NULL,
        PositionNumber nvarchar(100) NULL,
        EmploymentTypeCode nvarchar(50) NULL,
        IsPrimaryPosition bit NULL,
        EmploymentPercentage decimal(18,8) NULL,
        ValidFrom datetimeoffset(7) NULL,
        ValidTo datetimeoffset(7) NULL,
        CONSTRAINT PK_Employment PRIMARY KEY (EmploymentNumber),
        -- Alternate key for organization-scoped foreign keys.
        CONSTRAINT UQ_Employment_Organization_EmploymentNumber
            UNIQUE (OrganizationCode, EmploymentNumber),
        CONSTRAINT FK_Employment_Employee FOREIGN KEY (OrganizationCode, EmployeeNumber)
            REFERENCES hr.Employee (OrganizationCode, EmployeeNumber),
        CONSTRAINT FK_Employment_Position FOREIGN KEY (OrganizationCode, PositionNumber)
            REFERENCES hr.Position (OrganizationCode, PositionNumber),
        CONSTRAINT FK_Employment_EmploymentType FOREIGN KEY (OrganizationCode, EmploymentTypeCode)
            REFERENCES hr.EmploymentType (OrganizationCode, TypeCode),
        CONSTRAINT CK_Employment_Number CHECK (LEN(TRIM(EmploymentNumber)) > 0),
        CONSTRAINT CK_Employment_Percentage CHECK
            (EmploymentPercentage IS NULL OR EmploymentPercentage BETWEEN 0 AND 100),
        CONSTRAINT CK_Employment_Dates CHECK
            (ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo)
    );

    CREATE TABLE hr.EmploymentDepartment
    (
        OrganizationCode nvarchar(50) NOT NULL,
        EmploymentNumber nvarchar(100) NOT NULL,
        DepartmentCode nvarchar(100) NOT NULL,
        AllocationPercentage decimal(18,8) NULL,
        ValidFrom datetimeoffset(7) NULL,
        ValidTo datetimeoffset(7) NULL,
        CONSTRAINT PK_EmploymentDepartment PRIMARY KEY
            (OrganizationCode, EmploymentNumber, DepartmentCode),
        CONSTRAINT FK_EmploymentDepartment_Employment FOREIGN KEY
            (OrganizationCode, EmploymentNumber)
            REFERENCES hr.Employment (OrganizationCode, EmploymentNumber),
        CONSTRAINT FK_EmploymentDepartment_Department FOREIGN KEY
            (OrganizationCode, DepartmentCode)
            REFERENCES hr.Department (OrganizationCode, DepartmentCode),
        CONSTRAINT CK_EmploymentDepartment_Percentage CHECK
            (AllocationPercentage IS NULL OR AllocationPercentage BETWEEN 0 AND 100),
        CONSTRAINT CK_EmploymentDepartment_Dates CHECK
            (ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo)
    );

    CREATE TABLE hr.AssignmentRole
    (
        RoleCode varchar(30) NOT NULL,
        Name nvarchar(100) NOT NULL,
        CONSTRAINT PK_AssignmentRole PRIMARY KEY (RoleCode),
        CONSTRAINT CK_AssignmentRole_Code CHECK (LEN(TRIM(RoleCode)) > 0)
    );

    CREATE TABLE hr.DepartmentRoleAssignment
    (
        OrganizationCode nvarchar(50) NOT NULL,
        DepartmentCode nvarchar(100) NOT NULL,
        EmployeeNumber nvarchar(100) NOT NULL,
        RoleCode varchar(30) NOT NULL,
        ValidFrom datetimeoffset(7) NULL,
        ValidTo datetimeoffset(7) NULL,
        CONSTRAINT PK_DepartmentRoleAssignment PRIMARY KEY
            (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode),
        CONSTRAINT FK_DepartmentRoleAssignment_Department FOREIGN KEY
            (OrganizationCode, DepartmentCode)
            REFERENCES hr.Department (OrganizationCode, DepartmentCode),
        CONSTRAINT FK_DepartmentRoleAssignment_Employee FOREIGN KEY
            (OrganizationCode, EmployeeNumber)
            REFERENCES hr.Employee (OrganizationCode, EmployeeNumber),
        CONSTRAINT FK_DepartmentRoleAssignment_AssignmentRole FOREIGN KEY (RoleCode)
            REFERENCES hr.AssignmentRole (RoleCode),
        CONSTRAINT CK_DepartmentRoleAssignment_Dates CHECK
            (ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo)
    );

    CREATE TABLE hr.Leader
    (
        OrganizationCode nvarchar(50) NOT NULL,
        EmployeeNumber nvarchar(100) NOT NULL,
        CONSTRAINT PK_Leader PRIMARY KEY (OrganizationCode, EmployeeNumber),
        CONSTRAINT FK_Leader_Employee FOREIGN KEY (OrganizationCode, EmployeeNumber)
            REFERENCES hr.Employee (OrganizationCode, EmployeeNumber)
    );

    CREATE TABLE hr.DepartmentEmployee
    (
        OrganizationCode nvarchar(50) NOT NULL,
        DepartmentCode nvarchar(100) NOT NULL,
        EmployeeNumber nvarchar(100) NOT NULL,
        RoleCode varchar(30) NOT NULL
            CONSTRAINT DF_DepartmentEmployee_RoleCode DEFAULT ('Member'),
        CONSTRAINT PK_DepartmentEmployee PRIMARY KEY
            (OrganizationCode, DepartmentCode, EmployeeNumber),
        CONSTRAINT FK_DepartmentEmployee_DepartmentRoleAssignment FOREIGN KEY
            (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
            REFERENCES hr.DepartmentRoleAssignment
                (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode),
        CONSTRAINT CK_DepartmentEmployee_RoleCode CHECK (RoleCode = 'Member')
    );

    CREATE TABLE hr.DepartmentLeadership
    (
        OrganizationCode nvarchar(50) NOT NULL,
        DepartmentCode nvarchar(100) NOT NULL,
        LeaderEmployeeNumber nvarchar(100) NOT NULL,
        RoleCode varchar(30) NOT NULL,
        CONSTRAINT PK_DepartmentLeadership PRIMARY KEY
            (OrganizationCode, DepartmentCode, LeaderEmployeeNumber, RoleCode),
        CONSTRAINT FK_DepartmentLeadership_Leader FOREIGN KEY
            (OrganizationCode, LeaderEmployeeNumber)
            REFERENCES hr.Leader (OrganizationCode, EmployeeNumber),
        CONSTRAINT FK_DepartmentLeadership_DepartmentRoleAssignment FOREIGN KEY
            (OrganizationCode, DepartmentCode, LeaderEmployeeNumber, RoleCode)
            REFERENCES hr.DepartmentRoleAssignment
                (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode),
        CONSTRAINT CK_DepartmentLeadership_RoleCode CHECK
            (RoleCode IN ('Leader', 'DeputyLeader'))
    );

    CREATE TABLE hr.ReportingRelationship
    (
        OrganizationCode nvarchar(50) NOT NULL,
        EmploymentNumber nvarchar(100) NOT NULL,
        LeaderEmployeeNumber nvarchar(100) NOT NULL,
        ReportingPercentage decimal(18,8) NULL,
        IsInferred bit NOT NULL,
        ValidFrom datetimeoffset(7) NULL,
        ValidTo datetimeoffset(7) NULL,
        CONSTRAINT PK_ReportingRelationship PRIMARY KEY
            (OrganizationCode, EmploymentNumber, LeaderEmployeeNumber),
        CONSTRAINT FK_ReportingRelationship_Employment FOREIGN KEY
            (OrganizationCode, EmploymentNumber)
            REFERENCES hr.Employment (OrganizationCode, EmploymentNumber),
        CONSTRAINT FK_ReportingRelationship_Leader FOREIGN KEY
            (OrganizationCode, LeaderEmployeeNumber)
            REFERENCES hr.Leader (OrganizationCode, EmployeeNumber),
        CONSTRAINT CK_ReportingRelationship_Percentage CHECK
            (ReportingPercentage IS NULL OR ReportingPercentage BETWEEN 0 AND 100),
        CONSTRAINT CK_ReportingRelationship_Dates CHECK
            (ValidFrom IS NULL OR ValidTo IS NULL OR ValidFrom <= ValidTo)
    );

    -- FK reverse lookup indexes are not created automatically by SQL Server.
    CREATE INDEX IX_Department_ParentDepartment
        ON hr.Department (OrganizationCode, ParentDepartmentCode);
    CREATE INDEX IX_Position_JobClassification
        ON hr.Position (OrganizationCode, ClassificationCode);
    CREATE INDEX IX_Employment_Employee
        ON hr.Employment (OrganizationCode, EmployeeNumber);
    CREATE INDEX IX_Employment_Position
        ON hr.Employment (OrganizationCode, PositionNumber);
    CREATE INDEX IX_Employment_EmploymentType
        ON hr.Employment (OrganizationCode, EmploymentTypeCode);
    CREATE INDEX IX_EmploymentDepartment_Department
        ON hr.EmploymentDepartment (OrganizationCode, DepartmentCode);
    CREATE INDEX IX_DepartmentRoleAssignment_Employee
        ON hr.DepartmentRoleAssignment (OrganizationCode, EmployeeNumber);
    CREATE INDEX IX_DepartmentRoleAssignment_AssignmentRole
        ON hr.DepartmentRoleAssignment (RoleCode);
    CREATE INDEX IX_DepartmentEmployee_Employee
        ON hr.DepartmentEmployee (OrganizationCode, EmployeeNumber);
    CREATE INDEX IX_DepartmentLeadership_Leader
        ON hr.DepartmentLeadership (OrganizationCode, LeaderEmployeeNumber);
    CREATE INDEX IX_ReportingRelationship_Leader
        ON hr.ReportingRelationship (OrganizationCode, LeaderEmployeeNumber);

    -- Domain role definitions; not a claim that DPH contains deputy assignments.
    INSERT hr.AssignmentRole (RoleCode, Name)
    VALUES ('Member', N'Department member'),
           ('Leader', N'Department leader'),
           ('DeputyLeader', N'Deputy department leader');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- Confirm actual physical tables created in this database.
SELECT
    DB_NAME() AS DatabaseName,
    s.name AS SchemaName,
    t.name AS TableName
FROM sys.tables AS t
JOIN sys.schemas AS s ON s.schema_id = t.schema_id
WHERE s.name = N'hr'
ORDER BY t.name;
GO
