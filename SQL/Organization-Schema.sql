CREATE TABLE [hr].[Organization] (
    [OrganizationCode]   NVARCHAR (50)  NOT NULL,
    [Name]               NVARCHAR (255) NOT NULL,
    [RegistrationNumber] NVARCHAR (50)  NULL,
    CONSTRAINT [PK_Organization] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC),
    CONSTRAINT [CK_Organization_Code] CHECK (len(Trim([OrganizationCode]))>(0))
);


GO

CREATE TABLE [hr].[DepartmentEmployee] (
    [OrganizationCode] NVARCHAR (50)  NOT NULL,
    [DepartmentCode]   NVARCHAR (100) NOT NULL,
    [EmployeeNumber]   NVARCHAR (100) NOT NULL,
    [RoleCode]         VARCHAR (30)   CONSTRAINT [DF_DepartmentEmployee_RoleCode] DEFAULT ('Member') NOT NULL,
    CONSTRAINT [PK_DepartmentEmployee] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [DepartmentCode] ASC, [EmployeeNumber] ASC),
    CONSTRAINT [CK_DepartmentEmployee_RoleCode] CHECK ([RoleCode]='Member'),
    CONSTRAINT [FK_DepartmentEmployee_DepartmentRoleAssignment] FOREIGN KEY ([OrganizationCode], [DepartmentCode], [EmployeeNumber], [RoleCode]) REFERENCES [hr].[DepartmentRoleAssignment] ([OrganizationCode], [DepartmentCode], [EmployeeNumber], [RoleCode])
);


GO

CREATE TABLE [hr].[Leader] (
    [OrganizationCode] NVARCHAR (50)  NOT NULL,
    [EmployeeNumber]   NVARCHAR (100) NOT NULL,
    CONSTRAINT [PK_Leader] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [EmployeeNumber] ASC),
    CONSTRAINT [FK_Leader_Employee] FOREIGN KEY ([OrganizationCode], [EmployeeNumber]) REFERENCES [hr].[Employee] ([OrganizationCode], [EmployeeNumber])
);


GO

CREATE TABLE [hr].[Position] (
    [OrganizationCode] NVARCHAR (50)  NOT NULL,
    [PositionNumber]   NVARCHAR (100) NOT NULL,
    [EmployeeNumber]   NVARCHAR (100) NOT NULL,
    CONSTRAINT [PK_Position] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [EmployeeNumber] ASC, [PositionNumber] ASC),
    CONSTRAINT [CK_Position_Number] CHECK (len(Trim([PositionNumber]))>(0)),
    CONSTRAINT [FK_Position_Employee] FOREIGN KEY ([OrganizationCode], [EmployeeNumber]) REFERENCES [hr].[Employee] ([OrganizationCode], [EmployeeNumber])
);


GO

CREATE TABLE [hr].[Employee] (
    [OrganizationCode]       NVARCHAR (50)  NOT NULL,
    [EmployeeNumber]         NVARCHAR (100) NOT NULL,
    [FirstName]              NVARCHAR (255) NULL,
    [LastName]               NVARCHAR (255) NULL,
    [NationalIdentityNumber] VARCHAR (11)   NULL,
    [FiksExternalId]         NVARCHAR (256) NULL,
    CONSTRAINT [PK_Employee] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [EmployeeNumber] ASC),
    CONSTRAINT [CK_Employee_NationalIdentityNumber] CHECK ([NationalIdentityNumber] IS NULL OR datalength([NationalIdentityNumber])=(11) AND NOT ([NationalIdentityNumber]) collate Latin1_General_100_BIN2 like '%[^0-9]%'),
    CONSTRAINT [CK_Employee_Number] CHECK (len(Trim([EmployeeNumber]))>(0)),
    CONSTRAINT [FK_Employee_Organization] FOREIGN KEY ([OrganizationCode]) REFERENCES [hr].[Organization] ([OrganizationCode])
);


GO

CREATE TABLE [hr].[DepartmentRoleAssignment] (
    [OrganizationCode] NVARCHAR (50)      NOT NULL,
    [DepartmentCode]   NVARCHAR (100)     NOT NULL,
    [EmployeeNumber]   NVARCHAR (100)     NOT NULL,
    [RoleCode]         VARCHAR (30)       NOT NULL,
    [ValidFrom]        DATETIMEOFFSET (7) NULL,
    [ValidTo]          DATETIMEOFFSET (7) NULL,
    CONSTRAINT [PK_DepartmentRoleAssignment] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [DepartmentCode] ASC, [EmployeeNumber] ASC, [RoleCode] ASC),
    CONSTRAINT [CK_DepartmentRoleAssignment_Dates] CHECK ([ValidFrom] IS NULL OR [ValidTo] IS NULL OR [ValidFrom]<=[ValidTo]),
    CONSTRAINT [FK_DepartmentRoleAssignment_AssignmentRole] FOREIGN KEY ([RoleCode]) REFERENCES [hr].[AssignmentRole] ([RoleCode]),
    CONSTRAINT [FK_DepartmentRoleAssignment_Department] FOREIGN KEY ([OrganizationCode], [DepartmentCode]) REFERENCES [hr].[Department] ([OrganizationCode], [DepartmentCode]),
    CONSTRAINT [FK_DepartmentRoleAssignment_Employee] FOREIGN KEY ([OrganizationCode], [EmployeeNumber]) REFERENCES [hr].[Employee] ([OrganizationCode], [EmployeeNumber])
);


GO

CREATE TABLE [hr].[AssignmentRole] (
    [RoleCode] VARCHAR (30)   NOT NULL,
    [Name]     NVARCHAR (100) NOT NULL,
    CONSTRAINT [PK_AssignmentRole] PRIMARY KEY CLUSTERED ([RoleCode] ASC),
    CONSTRAINT [CK_AssignmentRole_Code] CHECK (len(Trim([RoleCode]))>(0))
);


GO

CREATE TABLE [hr].[JobClassification] (
    [OrganizationCode]   NVARCHAR (50)  NOT NULL,
    [ClassificationCode] NVARCHAR (100) NOT NULL,
    [Title]              NVARCHAR (255) NULL,
    CONSTRAINT [PK_JobClassification] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [ClassificationCode] ASC),
    CONSTRAINT [CK_JobClassification_Code] CHECK (len(Trim([ClassificationCode]))>(0)),
    CONSTRAINT [FK_JobClassification_Organization] FOREIGN KEY ([OrganizationCode]) REFERENCES [hr].[Organization] ([OrganizationCode])
);


GO

CREATE TABLE [hr].[Department] (
    [OrganizationCode]     NVARCHAR (50)  NOT NULL,
    [DepartmentCode]       NVARCHAR (100) NOT NULL,
    [Name]                 NVARCHAR (255) NOT NULL,
    [ParentDepartmentCode] NVARCHAR (100) NULL,
    CONSTRAINT [PK_Department] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [DepartmentCode] ASC),
    CONSTRAINT [CK_Department_Code] CHECK (len(Trim([DepartmentCode]))>(0)),
    CONSTRAINT [CK_Department_NotOwnParent] CHECK ([ParentDepartmentCode] IS NULL OR [DepartmentCode]<>[ParentDepartmentCode]),
    CONSTRAINT [FK_Department_Organization] FOREIGN KEY ([OrganizationCode]) REFERENCES [hr].[Organization] ([OrganizationCode]),
    CONSTRAINT [FK_Department_ParentDepartment] FOREIGN KEY ([OrganizationCode], [ParentDepartmentCode]) REFERENCES [hr].[Department] ([OrganizationCode], [DepartmentCode])
);


GO

CREATE TABLE [hr].[EmploymentDepartment] (
    [OrganizationCode]     NVARCHAR (50)      NOT NULL,
    [EmploymentNumber]     NVARCHAR (100)     NOT NULL,
    [DepartmentCode]       NVARCHAR (100)     NOT NULL,
    [AllocationPercentage] DECIMAL (18, 8)    NULL,
    [ValidFrom]            DATETIMEOFFSET (7) NULL,
    [ValidTo]              DATETIMEOFFSET (7) NULL,
    CONSTRAINT [PK_EmploymentDepartment] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [EmploymentNumber] ASC, [DepartmentCode] ASC),
    CONSTRAINT [CK_EmploymentDepartment_Dates] CHECK ([ValidFrom] IS NULL OR [ValidTo] IS NULL OR [ValidFrom]<=[ValidTo]),
    CONSTRAINT [CK_EmploymentDepartment_Percentage] CHECK ([AllocationPercentage] IS NULL OR [AllocationPercentage]>=(0) AND [AllocationPercentage]<=(100)),
    CONSTRAINT [FK_EmploymentDepartment_Department] FOREIGN KEY ([OrganizationCode], [DepartmentCode]) REFERENCES [hr].[Department] ([OrganizationCode], [DepartmentCode]),
    CONSTRAINT [FK_EmploymentDepartment_Employment] FOREIGN KEY ([OrganizationCode], [EmploymentNumber]) REFERENCES [hr].[Employment] ([OrganizationCode], [EmploymentNumber])
);


GO

CREATE TABLE [hr].[ReportingRelationship] (
    [OrganizationCode]     NVARCHAR (50)      NOT NULL,
    [EmploymentNumber]     NVARCHAR (100)     NOT NULL,
    [LeaderEmployeeNumber] NVARCHAR (100)     NOT NULL,
    [ReportingPercentage]  DECIMAL (18, 8)    NULL,
    [IsInferred]           BIT                NOT NULL,
    [ValidFrom]            DATETIMEOFFSET (7) NULL,
    [ValidTo]              DATETIMEOFFSET (7) NULL,
    CONSTRAINT [PK_ReportingRelationship] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [EmploymentNumber] ASC, [LeaderEmployeeNumber] ASC),
    CONSTRAINT [CK_ReportingRelationship_Dates] CHECK ([ValidFrom] IS NULL OR [ValidTo] IS NULL OR [ValidFrom]<=[ValidTo]),
    CONSTRAINT [CK_ReportingRelationship_Percentage] CHECK ([ReportingPercentage] IS NULL OR [ReportingPercentage]>=(0) AND [ReportingPercentage]<=(100)),
    CONSTRAINT [FK_ReportingRelationship_Employment] FOREIGN KEY ([OrganizationCode], [EmploymentNumber]) REFERENCES [hr].[Employment] ([OrganizationCode], [EmploymentNumber]),
    CONSTRAINT [FK_ReportingRelationship_Leader] FOREIGN KEY ([OrganizationCode], [LeaderEmployeeNumber]) REFERENCES [hr].[Leader] ([OrganizationCode], [EmployeeNumber])
);


GO

CREATE TABLE [hr].[EmploymentType] (
    [OrganizationCode] NVARCHAR (50)  NOT NULL,
    [TypeCode]         NVARCHAR (50)  NOT NULL,
    [Name]             NVARCHAR (255) NULL,
    CONSTRAINT [PK_EmploymentType] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [TypeCode] ASC),
    CONSTRAINT [CK_EmploymentType_Code] CHECK (len(Trim([TypeCode]))>(0)),
    CONSTRAINT [FK_EmploymentType_Organization] FOREIGN KEY ([OrganizationCode]) REFERENCES [hr].[Organization] ([OrganizationCode])
);


GO

CREATE TABLE [hr].[DepartmentLeadership] (
    [OrganizationCode]     NVARCHAR (50)  NOT NULL,
    [DepartmentCode]       NVARCHAR (100) NOT NULL,
    [LeaderEmployeeNumber] NVARCHAR (100) NOT NULL,
    [RoleCode]             VARCHAR (30)   NOT NULL,
    CONSTRAINT [PK_DepartmentLeadership] PRIMARY KEY CLUSTERED ([OrganizationCode] ASC, [DepartmentCode] ASC, [LeaderEmployeeNumber] ASC, [RoleCode] ASC),
    CONSTRAINT [CK_DepartmentLeadership_RoleCode] CHECK ([RoleCode]='DeputyLeader' OR [RoleCode]='Leader'),
    CONSTRAINT [FK_DepartmentLeadership_DepartmentRoleAssignment] FOREIGN KEY ([OrganizationCode], [DepartmentCode], [LeaderEmployeeNumber], [RoleCode]) REFERENCES [hr].[DepartmentRoleAssignment] ([OrganizationCode], [DepartmentCode], [EmployeeNumber], [RoleCode]),
    CONSTRAINT [FK_DepartmentLeadership_Leader] FOREIGN KEY ([OrganizationCode], [LeaderEmployeeNumber]) REFERENCES [hr].[Leader] ([OrganizationCode], [EmployeeNumber])
);


GO

CREATE TABLE [hr].[Employment] (
    [EmploymentNumber]     NVARCHAR (100)     NOT NULL,
    [OrganizationCode]     NVARCHAR (50)      NOT NULL,
    [EmployeeNumber]       NVARCHAR (100)     NOT NULL,
    [PositionNumber]       NVARCHAR (100)     NULL,
    [EmploymentTypeCode]   NVARCHAR (50)      NULL,
    [IsPrimaryPosition]    BIT                NULL,
    [EmploymentPercentage] DECIMAL (18, 8)    NULL,
    [ValidFrom]            DATETIMEOFFSET (7) NULL,
    [ValidTo]              DATETIMEOFFSET (7) NULL,
    [ClassificationCode]   NVARCHAR (100)     NULL,
    CONSTRAINT [PK_Employment] PRIMARY KEY CLUSTERED ([EmploymentNumber] ASC),
    CONSTRAINT [CK_Employment_Dates] CHECK ([ValidFrom] IS NULL OR [ValidTo] IS NULL OR [ValidFrom]<=[ValidTo]),
    CONSTRAINT [CK_Employment_Number] CHECK (len(Trim([EmploymentNumber]))>(0)),
    CONSTRAINT [CK_Employment_Percentage] CHECK ([EmploymentPercentage] IS NULL OR [EmploymentPercentage]>=(0) AND [EmploymentPercentage]<=(100)),
    CONSTRAINT [FK_Employment_Employee] FOREIGN KEY ([OrganizationCode], [EmployeeNumber]) REFERENCES [hr].[Employee] ([OrganizationCode], [EmployeeNumber]),
    CONSTRAINT [FK_Employment_EmploymentType] FOREIGN KEY ([OrganizationCode], [EmploymentTypeCode]) REFERENCES [hr].[EmploymentType] ([OrganizationCode], [TypeCode]),
    CONSTRAINT [FK_Employment_JobClassification] FOREIGN KEY ([OrganizationCode], [ClassificationCode]) REFERENCES [hr].[JobClassification] ([OrganizationCode], [ClassificationCode]),
    CONSTRAINT [FK_Employment_Position] FOREIGN KEY ([OrganizationCode], [EmployeeNumber], [PositionNumber]) REFERENCES [hr].[Position] ([OrganizationCode], [EmployeeNumber], [PositionNumber]),
    CONSTRAINT [UQ_Employment_Organization_EmploymentNumber] UNIQUE NONCLUSTERED ([OrganizationCode] ASC, [EmploymentNumber] ASC)
);


GO

CREATE NONCLUSTERED INDEX [IX_Department_ParentDepartment]
    ON [hr].[Department]([OrganizationCode] ASC, [ParentDepartmentCode] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_DepartmentLeadership_Leader]
    ON [hr].[DepartmentLeadership]([OrganizationCode] ASC, [LeaderEmployeeNumber] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_Employment_Employee]
    ON [hr].[Employment]([OrganizationCode] ASC, [EmployeeNumber] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_Employment_EmploymentType]
    ON [hr].[Employment]([OrganizationCode] ASC, [EmploymentTypeCode] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_Employment_Position]
    ON [hr].[Employment]([OrganizationCode] ASC, [EmployeeNumber] ASC, [PositionNumber] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_ReportingRelationship_Leader]
    ON [hr].[ReportingRelationship]([OrganizationCode] ASC, [LeaderEmployeeNumber] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_Employment_JobClassification]
    ON [hr].[Employment]([OrganizationCode] ASC, [ClassificationCode] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_EmploymentDepartment_Department]
    ON [hr].[EmploymentDepartment]([OrganizationCode] ASC, [DepartmentCode] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_DepartmentRoleAssignment_Employee]
    ON [hr].[DepartmentRoleAssignment]([OrganizationCode] ASC, [EmployeeNumber] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_DepartmentRoleAssignment_AssignmentRole]
    ON [hr].[DepartmentRoleAssignment]([RoleCode] ASC);


GO

CREATE NONCLUSTERED INDEX [IX_DepartmentEmployee_Employee]
    ON [hr].[DepartmentEmployee]([OrganizationCode] ASC, [EmployeeNumber] ASC);


GO

CREATE   PROCEDURE [sync].[RefreshFromDPH]
AS
BEGIN
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_WARNINGS ON;
SET LOCK_TIMEOUT 30000;

IF DB_NAME() <> N'DPH_ORG'
    THROW 51000, 'Wrong database context. No changes made.', 1;
IF DB_ID(N'DPH') IS NULL
    THROW 51000, 'Source database DPH is not visible.', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, 'Run outside an existing transaction.', 1;

SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @LockResult int;
    EXEC @LockResult = sys.sp_getapplock
        @Resource = N'DPH_ORG.FullRefresh',
        @LockMode = 'Exclusive',
        @LockOwner = 'Transaction',
        @LockTimeout = 30000;
    IF @LockResult < 0
        THROW 51000, 'Another refresh is running or lock acquisition failed.', 1;

    -- Execute in a nested scope so source name/column binding errors are
    -- also caught by the outer TRY/CATCH.
    DECLARE @Sql nvarchar(max) = N'DECLARE @At datetimeoffset(7) = SYSDATETIMEOFFSET();

-- Verify scope before destroying any previous snapshot.
IF EXISTS (SELECT 1 FROM hr.Organization WHERE OrganizationCode <> N''101'')
    THROW 51001, ''Target includes organizations other than 101. Refresh refused.'', 1;

-- Stage the source scope and required keys before any target delete.
SELECT DISTINCT
    CONVERT(nvarchar(50), c.companyId) COLLATE DATABASE_DEFAULT AS OrganizationCode,
    c.companyName AS Name,
    c.companyRegistrationNumber AS RegistrationNumber
INTO #Organization
FROM DPH.dbo.ERP_Companies c
WHERE c.companyId = ''101'';

SELECT DISTINCT
    TRIM(d.org_enhet) COLLATE DATABASE_DEFAULT AS DepartmentCode,
    d.org_enhet_navn AS Name,
    NULLIF(TRIM(d.overordnet_org_enhet), '''') COLLATE DATABASE_DEFAULT AS ParentDepartmentCode
INTO #Department
FROM DPH.dbo.Generated_ska100_bht_org d
WHERE d.client = ''101''
  AND NULLIF(TRIM(d.org_enhet), '''') IS NOT NULL;

-- B005 is an observed source catalogue unit excluded by the generated
-- hierarchy. Its own parent could not be established from the checked
-- ORGENHET -> ORGENHET relation. Treat it as a root of the extracted
-- hierarchy only when needed by children. Never detach those children.
IF EXISTS (SELECT 1 FROM #Department WHERE ParentDepartmentCode = N''B005'')
   AND NOT EXISTS (SELECT 1 FROM #Department WHERE DepartmentCode = N''B005'')
BEGIN
    INSERT #Department (DepartmentCode, Name, ParentDepartmentCode)
    SELECT TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT,
           MAX(TRIM(a.description)),
           NULL
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''101''
      AND a.attributeName = ''ORGENHET''
      AND TRIM(a.attributeValue) = ''B005''
      AND NULLIF(TRIM(a.description), '''') IS NOT NULL
    GROUP BY TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT
    HAVING COUNT(DISTINCT TRIM(a.description)) = 1;

    IF NOT EXISTS (SELECT 1 FROM #Department WHERE DepartmentCode = N''B005'')
        THROW 51008, ''B005 parent is missing or has an ambiguous catalogue name. Previous snapshot retained.'', 1;
END;

SELECT DISTINCT
    TRIM(e.personId) COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    e.firstName AS FirstName,
    e.surname AS LastName
INTO #Employee
FROM DPH.dbo.ERP_Employees e
WHERE e.companyId = ''101'';

SELECT DISTINCT
    NULLIF(TRIM(CONVERT(nvarchar(4000), e.employmentId)), N'''') COLLATE DATABASE_DEFAULT AS EmploymentNumber,
    TRIM(e.personId) COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    NULLIF(TRIM(e.positionId), '''') COLLATE DATABASE_DEFAULT AS PositionNumber,
    NULLIF(TRIM(e.employmentType), '''') COLLATE DATABASE_DEFAULT AS EmploymentTypeCode,
    NULLIF(TRIM(e.positionCodeId), '''') COLLATE DATABASE_DEFAULT AS ClassificationCode,
    e.isMainPosition AS IsPrimaryPosition,
    e.allocationPercentage AS EmploymentPercentage,
    e.employmentStartDate AS ValidFrom,
    e.employmentEndDate AS ValidTo
INTO #Employment
FROM DPH.dbo.ERP_Employments e
WHERE e.companyId = ''101'';

IF (SELECT COUNT_BIG(*) FROM #Organization) <> 1
   OR NOT EXISTS (SELECT 1 FROM #Department)
   OR NOT EXISTS (SELECT 1 FROM #Employee)
   OR NOT EXISTS (SELECT 1 FROM #Employment)
    THROW 51002, ''Source organization or core data missing. Previous snapshot retained.'', 1;

IF EXISTS
(
    SELECT EmploymentNumber FROM #Employment
    GROUP BY EmploymentNumber
    HAVING EmploymentNumber IS NULL OR COUNT_BIG(*) > 1
)
    THROW 51003, ''Missing or non-unique EmploymentNumber. Previous snapshot retained.'', 1;

-- Stage current department relationships for the existing source mapping M0.
SELECT DISTINCT
    e.EmploymentNumber,
    d.DepartmentCode
INTO #EmploymentDepartment
FROM #Employment e
JOIN DPH.dbo.ERP_Employments_Relations r
  ON r.companyId = ''101''
 AND TRIM(r.personId) COLLATE DATABASE_DEFAULT = e.EmployeeNumber
 AND NULLIF(TRIM(CONVERT(nvarchar(4000), r.employmentId)), N'''') COLLATE DATABASE_DEFAULT = e.EmploymentNumber
 AND (NULLIF(TRIM(r.positionId), '''') COLLATE DATABASE_DEFAULT = e.PositionNumber
      OR (NULLIF(TRIM(r.positionId), '''') IS NULL AND e.PositionNumber IS NULL))
JOIN #Department d
  ON TRIM(r.dimValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeId = ''M0''
  AND (r.relationDateFrom IS NULL OR r.relationDateFrom <= @At)
  AND (r.relationDateTo IS NULL OR r.relationDateTo > @At);

-- Current organization leadership, using the previously working DPH mapping.
-- Multiple candidates are preserved; no deputy assignment is invented.
SELECT DISTINCT
    d.DepartmentCode,
    TRIM(r.relationValue) COLLATE DATABASE_DEFAULT AS LeaderEmployeeNumber
INTO #Leadership
FROM #Department d
JOIN DPH.dbo.ERP_Attribute_Relations r
  ON r.companyId = ''101''
 AND TRIM(r.attributeValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeName = ''ORGENHET''
  AND r.relatedAttributeName = ''RESSNR''
  AND r.relationValueStatus = ''N''
  AND NULLIF(TRIM(r.relationValue), '''') IS NOT NULL
  AND r.relationDateFrom <= @At
  AND (r.relationDateTo IS NULL OR r.relationDateTo > @At);

-- Do not publish a missing relationship source as an empty organization.
IF NOT EXISTS (SELECT 1 FROM #EmploymentDepartment)
   OR NOT EXISTS (SELECT 1 FROM #Leadership)
    THROW 51004, ''No department or leader relationships found. Previous snapshot retained.'', 1;

-- Validate the canonical relation endpoints. No invented employee or parent.
IF EXISTS
(
    SELECT 1 FROM #Employment e
    WHERE NOT EXISTS (SELECT 1 FROM #Employee p WHERE p.EmployeeNumber = e.EmployeeNumber)
)
    THROW 51005, ''Employment refers to a missing employee. Previous snapshot retained.'', 1;

IF EXISTS
(
    SELECT 1 FROM #Leadership l
    WHERE NOT EXISTS (SELECT 1 FROM #Employee p WHERE p.EmployeeNumber = l.LeaderEmployeeNumber)
)
    THROW 51006, ''Department leader refers to a missing employee. Previous snapshot retained.'', 1;

-- Stage lookup codes, including observed codes whose descriptions are absent.
WITH candidates AS
(
    SELECT TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT AS Code,
           NULLIF(TRIM(a.description), '''') COLLATE DATABASE_DEFAULT AS Name
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''101'' AND a.attributeName = ''ANSTYPE''
      AND NULLIF(TRIM(a.attributeValue), '''') IS NOT NULL
    UNION ALL
    SELECT e.EmploymentTypeCode, NULL
    FROM #Employment e WHERE e.EmploymentTypeCode IS NOT NULL
)
SELECT Code, CASE WHEN COUNT(DISTINCT Name) = 1 THEN MAX(Name) END AS Name
INTO #EmploymentType
FROM candidates
GROUP BY Code;

WITH candidates AS
(
    SELECT TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT AS Code,
           NULLIF(TRIM(a.description), '''') COLLATE DATABASE_DEFAULT AS Title
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''101'' AND a.attributeName IN (''STKODE'', ''ALTSTKODE'')
      AND NULLIF(TRIM(a.attributeValue), '''') IS NOT NULL
    UNION ALL
    SELECT e.ClassificationCode, NULL
    FROM #Employment e WHERE e.ClassificationCode IS NOT NULL
)
SELECT Code, CASE WHEN COUNT(DISTINCT Title) = 1 THEN MAX(Title) END AS Title
INTO #JobClassification
FROM candidates
GROUP BY Code;

-- Full replacement: child-to-parent deletes with all constraints enabled.
DELETE FROM hr.ReportingRelationship;
DELETE FROM hr.DepartmentLeadership;
DELETE FROM hr.DepartmentEmployee;
DELETE FROM hr.Leader;
DELETE FROM hr.DepartmentRoleAssignment;
DELETE FROM hr.AssignmentRole;
DELETE FROM hr.EmploymentDepartment;
DELETE FROM hr.Employment;
DELETE FROM hr.Position;
DELETE FROM hr.JobClassification;
DELETE FROM hr.EmploymentType;
DELETE FROM hr.Employee;
DELETE FROM hr.Department;
DELETE FROM hr.Organization;

-- Reload in principal-to-dependent order. No changes to DPH.
INSERT hr.Organization (OrganizationCode, Name, RegistrationNumber)
SELECT OrganizationCode, Name, RegistrationNumber FROM #Organization;

INSERT hr.Department (OrganizationCode, DepartmentCode, Name, ParentDepartmentCode)
SELECT N''101'', DepartmentCode, Name, ParentDepartmentCode FROM #Department;

-- A self FK does not prevent longer cycles; require every department
-- to be reachable from a root in the new snapshot.
DECLARE @Reachable bigint;
WITH tree AS
(
    SELECT DepartmentCode FROM hr.Department
    WHERE OrganizationCode = N''101'' AND ParentDepartmentCode IS NULL
    UNION ALL
    SELECT d.DepartmentCode
    FROM hr.Department d
    JOIN tree t ON d.ParentDepartmentCode = t.DepartmentCode
    WHERE d.OrganizationCode = N''101''
)
SELECT @Reachable = COUNT_BIG(*) FROM tree OPTION (MAXRECURSION 0);

IF @Reachable <> (SELECT COUNT_BIG(*) FROM hr.Department)
    THROW 51007, ''Department hierarchy is not acyclic. Previous snapshot retained.'', 1;

INSERT hr.Employee (OrganizationCode, EmployeeNumber, FirstName, LastName,
                    NationalIdentityNumber, FiksExternalId)
SELECT N''101'', EmployeeNumber, FirstName, LastName, NULL, NULL
FROM #Employee;

INSERT hr.EmploymentType (OrganizationCode, TypeCode, Name)
SELECT N''101'', Code, Name FROM #EmploymentType;

INSERT hr.JobClassification (OrganizationCode, ClassificationCode, Title)
SELECT N''101'', Code, Title FROM #JobClassification;

-- positionId is scoped to the employee, not the organization.
-- Classification is a fact of the individual employment record.
INSERT hr.Position (OrganizationCode, EmployeeNumber, PositionNumber)
SELECT DISTINCT N''101'', EmployeeNumber, PositionNumber
FROM #Employment
WHERE PositionNumber IS NOT NULL;

INSERT hr.Employment
    (EmploymentNumber, OrganizationCode, EmployeeNumber, PositionNumber,
     ClassificationCode, EmploymentTypeCode, IsPrimaryPosition,
     EmploymentPercentage, ValidFrom, ValidTo)
SELECT EmploymentNumber, N''101'', EmployeeNumber, PositionNumber,
       ClassificationCode, EmploymentTypeCode, IsPrimaryPosition,
       EmploymentPercentage, ValidFrom, ValidTo
FROM #Employment;

INSERT hr.EmploymentDepartment (OrganizationCode, EmploymentNumber, DepartmentCode)
SELECT N''101'', EmploymentNumber, DepartmentCode FROM #EmploymentDepartment;

INSERT hr.AssignmentRole (RoleCode, Name)
VALUES (''Member'', N''Department member''),
       (''Leader'', N''Department leader''),
       (''DeputyLeader'', N''Deputy department leader'');

-- Member assignments are derived from date-current employment and its
-- current department. Do not guess start/end or department allocation.
INSERT hr.DepartmentRoleAssignment
    (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT DISTINCT e.OrganizationCode, ed.DepartmentCode, e.EmployeeNumber, ''Member''
FROM hr.Employment e
JOIN hr.EmploymentDepartment ed
  ON ed.OrganizationCode = e.OrganizationCode AND ed.EmploymentNumber = e.EmploymentNumber
WHERE e.ValidFrom <= @At
  AND (e.ValidTo IS NULL OR e.ValidTo >= @At);

INSERT hr.DepartmentRoleAssignment
    (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT N''101'', DepartmentCode, LeaderEmployeeNumber, ''Leader''
FROM #Leadership;

INSERT hr.Leader (OrganizationCode, EmployeeNumber)
SELECT DISTINCT OrganizationCode, EmployeeNumber
FROM hr.DepartmentRoleAssignment
WHERE RoleCode IN (''Leader'', ''DeputyLeader'');

INSERT hr.DepartmentEmployee (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode
FROM hr.DepartmentRoleAssignment
WHERE RoleCode = ''Member'';

INSERT hr.DepartmentLeadership (OrganizationCode, DepartmentCode, LeaderEmployeeNumber, RoleCode)
SELECT OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode
FROM hr.DepartmentRoleAssignment
WHERE RoleCode IN (''Leader'', ''DeputyLeader'');

-- Candidate reporting relationships only; not authoritative for authorization.
INSERT hr.ReportingRelationship
    (OrganizationCode, EmploymentNumber, LeaderEmployeeNumber, ReportingPercentage, IsInferred)
SELECT DISTINCT e.OrganizationCode, e.EmploymentNumber, l.LeaderEmployeeNumber, NULL, 1
FROM hr.Employment e
JOIN hr.EmploymentDepartment ed
  ON ed.OrganizationCode = e.OrganizationCode AND ed.EmploymentNumber = e.EmploymentNumber
JOIN hr.DepartmentLeadership l
  ON l.OrganizationCode = ed.OrganizationCode AND l.DepartmentCode = ed.DepartmentCode
WHERE e.ValidFrom <= @At
  AND (e.ValidTo IS NULL OR e.ValidTo >= @At)
  AND e.EmployeeNumber <> l.LeaderEmployeeNumber
  AND l.RoleCode = ''Leader'';
';
    EXEC sys.sp_executesql @Sql;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    THROW;
END CATCH;
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- Result counts after successful commit.
SELECT N'Organization' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Organization
UNION ALL
SELECT N'Department' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Department
UNION ALL
SELECT N'Employee' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Employee
UNION ALL
SELECT N'EmploymentType' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.EmploymentType
UNION ALL
SELECT N'JobClassification' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.JobClassification
UNION ALL
SELECT N'Position' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Position
UNION ALL
SELECT N'Employment' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Employment
UNION ALL
SELECT N'EmploymentDepartment' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.EmploymentDepartment
UNION ALL
SELECT N'AssignmentRole' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.AssignmentRole
UNION ALL
SELECT N'DepartmentRoleAssignment' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentRoleAssignment
UNION ALL
SELECT N'Leader' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Leader
UNION ALL
SELECT N'DepartmentEmployee' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentEmployee
UNION ALL
SELECT N'DepartmentLeadership' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentLeadership
UNION ALL
SELECT N'ReportingRelationship' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.ReportingRelationship
ORDER BY TableName;
END;

GO

CREATE SCHEMA [hr]
    AUTHORIZATION [dbo];


GO

CREATE SCHEMA [sync]
    AUTHORIZATION [dbo];


GO

