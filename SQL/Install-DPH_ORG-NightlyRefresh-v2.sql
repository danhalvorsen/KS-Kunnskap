/*
  Install DPH_ORG full refresh procedure and daily SQL Server Agent job.
  Revision 2: supplement verified catalogue department B005.
  Run on S2ADMPRD278 in Visual Studio. DPH and DPH_ORG are on that server.
  Change @RunAt below and rerun to reschedule. No refresh runs at installation.
  The job owner (current login on first install) needs DPH SELECT and DPH_ORG
  access. SQL Server Agent must be running. Do not use inferred reporting
  relationships for access control. All manual HR data is overwritten by
  the refresh, including unmapped national identity and Fiks identifiers.
*/
USE [DPH_ORG];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

-- Configuration: SQL Server's local clock.
DECLARE @RunAt time(0) = '02:00:00';

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY('ServerName'))) <> N'S2ADMPRD278'
    THROW 51000, 'Wrong server. This installation is for S2ADMPRD278.', 1;
IF DB_NAME() <> N'DPH_ORG' OR DB_ID(N'DPH') IS NULL
    THROW 51000, 'Wrong database context or missing DPH source.', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, 'Run outside an existing transaction.', 1;

IF SCHEMA_ID(N'sync') IS NULL
    EXEC(N'CREATE SCHEMA [sync] AUTHORIZATION [dbo];');

-- Install the same transactional refresh that was delivered separately.
DECLARE @ProcedureSql nvarchar(max) = N'CREATE OR ALTER PROCEDURE [sync].[RefreshFromDPH]
AS
BEGIN
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET ANSI_WARNINGS ON;
SET LOCK_TIMEOUT 30000;

IF DB_NAME() <> N''DPH_ORG''
    THROW 51000, ''Wrong database context. No changes made.'', 1;
IF DB_ID(N''DPH'') IS NULL
    THROW 51000, ''Source database DPH is not visible.'', 1;
IF @@TRANCOUNT <> 0
    THROW 51000, ''Run outside an existing transaction.'', 1;

SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @LockResult int;
    EXEC @LockResult = sys.sp_getapplock
        @Resource = N''DPH_ORG.FullRefresh'',
        @LockMode = ''Exclusive'',
        @LockOwner = ''Transaction'',
        @LockTimeout = 30000;
    IF @LockResult < 0
        THROW 51000, ''Another refresh is running or lock acquisition failed.'', 1;

    -- Execute in a nested scope so source name/column binding errors are
    -- also caught by the outer TRY/CATCH.
    DECLARE @Sql nvarchar(max) = N''DECLARE @At datetimeoffset(7) = SYSDATETIMEOFFSET();

-- Verify scope before destroying any previous snapshot.
IF EXISTS (SELECT 1 FROM hr.Organization WHERE OrganizationCode <> N''''101'''')
    THROW 51001, ''''Target includes organizations other than 101. Refresh refused.'''', 1;

-- Stage the source scope and required keys before any target delete.
SELECT DISTINCT
    CONVERT(nvarchar(50), c.companyId) COLLATE DATABASE_DEFAULT AS OrganizationCode,
    c.companyName AS Name,
    c.companyRegistrationNumber AS RegistrationNumber
INTO #Organization
FROM DPH.dbo.ERP_Companies c
WHERE c.companyId = ''''101'''';

SELECT DISTINCT
    TRIM(d.org_enhet) COLLATE DATABASE_DEFAULT AS DepartmentCode,
    d.org_enhet_navn AS Name,
    NULLIF(TRIM(d.overordnet_org_enhet), '''''''') COLLATE DATABASE_DEFAULT AS ParentDepartmentCode
INTO #Department
FROM DPH.dbo.Generated_ska100_bht_org d
WHERE d.client = ''''101''''
  AND NULLIF(TRIM(d.org_enhet), '''''''') IS NOT NULL;

-- B005 is an observed source catalogue unit excluded by the generated
-- hierarchy. Its own parent could not be established from the checked
-- ORGENHET -> ORGENHET relation. Treat it as a root of the extracted
-- hierarchy only when needed by children. Never detach those children.
IF EXISTS (SELECT 1 FROM #Department WHERE ParentDepartmentCode = N''''B005'''')
   AND NOT EXISTS (SELECT 1 FROM #Department WHERE DepartmentCode = N''''B005'''')
BEGIN
    INSERT #Department (DepartmentCode, Name, ParentDepartmentCode)
    SELECT TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT,
           MAX(TRIM(a.description)),
           NULL
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''''101''''
      AND a.attributeName = ''''ORGENHET''''
      AND TRIM(a.attributeValue) = ''''B005''''
      AND NULLIF(TRIM(a.description), '''''''') IS NOT NULL
    GROUP BY TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT
    HAVING COUNT(DISTINCT TRIM(a.description)) = 1;

    IF NOT EXISTS (SELECT 1 FROM #Department WHERE DepartmentCode = N''''B005'''')
        THROW 51008, ''''B005 parent is missing or has an ambiguous catalogue name. Previous snapshot retained.'''', 1;
END;

SELECT DISTINCT
    TRIM(e.personId) COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    e.firstName AS FirstName,
    e.surname AS LastName
INTO #Employee
FROM DPH.dbo.ERP_Employees e
WHERE e.companyId = ''''101'''';

SELECT DISTINCT
    NULLIF(TRIM(CONVERT(nvarchar(4000), e.employmentId)), N'''''''') COLLATE DATABASE_DEFAULT AS EmploymentNumber,
    TRIM(e.personId) COLLATE DATABASE_DEFAULT AS EmployeeNumber,
    NULLIF(TRIM(e.positionId), '''''''') COLLATE DATABASE_DEFAULT AS PositionNumber,
    NULLIF(TRIM(e.employmentType), '''''''') COLLATE DATABASE_DEFAULT AS EmploymentTypeCode,
    NULLIF(TRIM(e.positionCodeId), '''''''') COLLATE DATABASE_DEFAULT AS ClassificationCode,
    e.isMainPosition AS IsPrimaryPosition,
    e.allocationPercentage AS EmploymentPercentage,
    e.employmentStartDate AS ValidFrom,
    e.employmentEndDate AS ValidTo
INTO #Employment
FROM DPH.dbo.ERP_Employments e
WHERE e.companyId = ''''101'''';

IF (SELECT COUNT_BIG(*) FROM #Organization) <> 1
   OR NOT EXISTS (SELECT 1 FROM #Department)
   OR NOT EXISTS (SELECT 1 FROM #Employee)
   OR NOT EXISTS (SELECT 1 FROM #Employment)
    THROW 51002, ''''Source organization or core data missing. Previous snapshot retained.'''', 1;

IF EXISTS
(
    SELECT EmploymentNumber FROM #Employment
    GROUP BY EmploymentNumber
    HAVING EmploymentNumber IS NULL OR COUNT_BIG(*) > 1
)
    THROW 51003, ''''Missing or non-unique EmploymentNumber. Previous snapshot retained.'''', 1;

-- Stage current department relationships for the existing source mapping M0.
SELECT DISTINCT
    e.EmploymentNumber,
    d.DepartmentCode
INTO #EmploymentDepartment
FROM #Employment e
JOIN DPH.dbo.ERP_Employments_Relations r
  ON r.companyId = ''''101''''
 AND TRIM(r.personId) COLLATE DATABASE_DEFAULT = e.EmployeeNumber
 AND NULLIF(TRIM(CONVERT(nvarchar(4000), r.employmentId)), N'''''''') COLLATE DATABASE_DEFAULT = e.EmploymentNumber
 AND (NULLIF(TRIM(r.positionId), '''''''') COLLATE DATABASE_DEFAULT = e.PositionNumber
      OR (NULLIF(TRIM(r.positionId), '''''''') IS NULL AND e.PositionNumber IS NULL))
JOIN #Department d
  ON TRIM(r.dimValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeId = ''''M0''''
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
  ON r.companyId = ''''101''''
 AND TRIM(r.attributeValue) COLLATE DATABASE_DEFAULT = d.DepartmentCode
WHERE r.attributeName = ''''ORGENHET''''
  AND r.relatedAttributeName = ''''RESSNR''''
  AND r.relationValueStatus = ''''N''''
  AND NULLIF(TRIM(r.relationValue), '''''''') IS NOT NULL
  AND r.relationDateFrom <= @At
  AND (r.relationDateTo IS NULL OR r.relationDateTo > @At);

-- Do not publish a missing relationship source as an empty organization.
IF NOT EXISTS (SELECT 1 FROM #EmploymentDepartment)
   OR NOT EXISTS (SELECT 1 FROM #Leadership)
    THROW 51004, ''''No department or leader relationships found. Previous snapshot retained.'''', 1;

-- Validate the canonical relation endpoints. No invented employee or parent.
IF EXISTS
(
    SELECT 1 FROM #Employment e
    WHERE NOT EXISTS (SELECT 1 FROM #Employee p WHERE p.EmployeeNumber = e.EmployeeNumber)
)
    THROW 51005, ''''Employment refers to a missing employee. Previous snapshot retained.'''', 1;

IF EXISTS
(
    SELECT 1 FROM #Leadership l
    WHERE NOT EXISTS (SELECT 1 FROM #Employee p WHERE p.EmployeeNumber = l.LeaderEmployeeNumber)
)
    THROW 51006, ''''Department leader refers to a missing employee. Previous snapshot retained.'''', 1;

-- Stage lookup codes, including observed codes whose descriptions are absent.
WITH candidates AS
(
    SELECT TRIM(a.attributeValue) COLLATE DATABASE_DEFAULT AS Code,
           NULLIF(TRIM(a.description), '''''''') COLLATE DATABASE_DEFAULT AS Name
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''''101'''' AND a.attributeName = ''''ANSTYPE''''
      AND NULLIF(TRIM(a.attributeValue), '''''''') IS NOT NULL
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
           NULLIF(TRIM(a.description), '''''''') COLLATE DATABASE_DEFAULT AS Title
    FROM DPH.dbo.ERP_Attributes a
    WHERE a.companyId = ''''101'''' AND a.attributeName IN (''''STKODE'''', ''''ALTSTKODE'''')
      AND NULLIF(TRIM(a.attributeValue), '''''''') IS NOT NULL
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
SELECT N''''101'''', DepartmentCode, Name, ParentDepartmentCode FROM #Department;

-- A self FK does not prevent longer cycles; require every department
-- to be reachable from a root in the new snapshot.
DECLARE @Reachable bigint;
WITH tree AS
(
    SELECT DepartmentCode FROM hr.Department
    WHERE OrganizationCode = N''''101'''' AND ParentDepartmentCode IS NULL
    UNION ALL
    SELECT d.DepartmentCode
    FROM hr.Department d
    JOIN tree t ON d.ParentDepartmentCode = t.DepartmentCode
    WHERE d.OrganizationCode = N''''101''''
)
SELECT @Reachable = COUNT_BIG(*) FROM tree OPTION (MAXRECURSION 0);

IF @Reachable <> (SELECT COUNT_BIG(*) FROM hr.Department)
    THROW 51007, ''''Department hierarchy is not acyclic. Previous snapshot retained.'''', 1;

INSERT hr.Employee (OrganizationCode, EmployeeNumber, FirstName, LastName,
                    NationalIdentityNumber, FiksExternalId)
SELECT N''''101'''', EmployeeNumber, FirstName, LastName, NULL, NULL
FROM #Employee;

INSERT hr.EmploymentType (OrganizationCode, TypeCode, Name)
SELECT N''''101'''', Code, Name FROM #EmploymentType;

INSERT hr.JobClassification (OrganizationCode, ClassificationCode, Title)
SELECT N''''101'''', Code, Title FROM #JobClassification;

INSERT hr.Position (OrganizationCode, PositionNumber, ClassificationCode)
SELECT N''''101'''', PositionNumber,
       CASE WHEN COUNT(DISTINCT ClassificationCode) = 1 THEN MAX(ClassificationCode) END
FROM #Employment
WHERE PositionNumber IS NOT NULL
GROUP BY PositionNumber;

INSERT hr.Employment
    (EmploymentNumber, OrganizationCode, EmployeeNumber, PositionNumber,
     EmploymentTypeCode, IsPrimaryPosition, EmploymentPercentage, ValidFrom, ValidTo)
SELECT EmploymentNumber, N''''101'''', EmployeeNumber, PositionNumber,
       EmploymentTypeCode, IsPrimaryPosition, EmploymentPercentage, ValidFrom, ValidTo
FROM #Employment;

INSERT hr.EmploymentDepartment (OrganizationCode, EmploymentNumber, DepartmentCode)
SELECT N''''101'''', EmploymentNumber, DepartmentCode FROM #EmploymentDepartment;

INSERT hr.AssignmentRole (RoleCode, Name)
VALUES (''''Member'''', N''''Department member''''),
       (''''Leader'''', N''''Department leader''''),
       (''''DeputyLeader'''', N''''Deputy department leader'''');

-- Member assignments are derived from date-current employment and its
-- current department. Do not guess start/end or department allocation.
INSERT hr.DepartmentRoleAssignment
    (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT DISTINCT e.OrganizationCode, ed.DepartmentCode, e.EmployeeNumber, ''''Member''''
FROM hr.Employment e
JOIN hr.EmploymentDepartment ed
  ON ed.OrganizationCode = e.OrganizationCode AND ed.EmploymentNumber = e.EmploymentNumber
WHERE e.ValidFrom <= @At
  AND (e.ValidTo IS NULL OR e.ValidTo >= @At);

INSERT hr.DepartmentRoleAssignment
    (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT N''''101'''', DepartmentCode, LeaderEmployeeNumber, ''''Leader''''
FROM #Leadership;

INSERT hr.Leader (OrganizationCode, EmployeeNumber)
SELECT DISTINCT OrganizationCode, EmployeeNumber
FROM hr.DepartmentRoleAssignment
WHERE RoleCode IN (''''Leader'''', ''''DeputyLeader'''');

INSERT hr.DepartmentEmployee (OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode)
SELECT OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode
FROM hr.DepartmentRoleAssignment
WHERE RoleCode = ''''Member'''';

INSERT hr.DepartmentLeadership (OrganizationCode, DepartmentCode, LeaderEmployeeNumber, RoleCode)
SELECT OrganizationCode, DepartmentCode, EmployeeNumber, RoleCode
FROM hr.DepartmentRoleAssignment
WHERE RoleCode IN (''''Leader'''', ''''DeputyLeader'''');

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
  AND l.RoleCode = ''''Leader'''';
'';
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
SELECT N''Organization'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Organization
UNION ALL
SELECT N''Department'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Department
UNION ALL
SELECT N''Employee'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Employee
UNION ALL
SELECT N''EmploymentType'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.EmploymentType
UNION ALL
SELECT N''JobClassification'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.JobClassification
UNION ALL
SELECT N''Position'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Position
UNION ALL
SELECT N''Employment'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Employment
UNION ALL
SELECT N''EmploymentDepartment'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.EmploymentDepartment
UNION ALL
SELECT N''AssignmentRole'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.AssignmentRole
UNION ALL
SELECT N''DepartmentRoleAssignment'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentRoleAssignment
UNION ALL
SELECT N''Leader'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.Leader
UNION ALL
SELECT N''DepartmentEmployee'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentEmployee
UNION ALL
SELECT N''DepartmentLeadership'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.DepartmentLeadership
UNION ALL
SELECT N''ReportingRelationship'' AS TableName, COUNT_BIG(*) AS [RowCount] FROM hr.ReportingRelationship
ORDER BY TableName;
END;';
EXEC sys.sp_executesql @ProcedureSql;

-- Install or update only the schedule managed by this script.
DECLARE @JobName sysname = N'DPH_ORG.FullRefresh';
DECLARE @ScheduleName sysname = N'DPH_ORG.FullRefresh.Daily';
DECLARE @Description nvarchar(512) = N'Managed by Install-DPH_ORG-NightlyRefresh.sql';
DECLARE @Command nvarchar(max) = N'EXEC [sync].[RefreshFromDPH];';
DECLARE @JobId uniqueidentifier;
DECLARE @ScheduleId int;
DECLARE @StartTime int =
      DATEPART(HOUR, @RunAt) * 10000
    + DATEPART(MINUTE, @RunAt) * 100
    + DATEPART(SECOND, @RunAt);
DECLARE @StartDate int = CONVERT(int, CONVERT(char(8), GETDATE(), 112));
DECLARE @ReturnCode int;

BEGIN TRY
    BEGIN TRANSACTION;

    SELECT @JobId = job_id
    FROM msdb.dbo.sysjobs
    WHERE name = @JobName;

    IF @JobId IS NULL
    BEGIN
        EXEC @ReturnCode = msdb.dbo.sp_add_job
            @job_name = @JobName,
            @enabled = 1,
            @description = @Description,
            @job_id = @JobId OUTPUT;
        IF @ReturnCode <> 0
            THROW 51020, 'SQL Agent job creation failed.', 1;

        EXEC @ReturnCode = msdb.dbo.sp_add_jobstep
            @job_id = @JobId,
            @step_name = N'Full refresh from DPH',
            @subsystem = N'TSQL',
            @database_name = N'DPH_ORG',
            @command = @Command,
            @on_success_action = 1,
            @on_fail_action = 2,
            @retry_attempts = 0;
        IF @ReturnCode <> 0
            THROW 51021, 'SQL Agent step creation failed.', 1;

        EXEC @ReturnCode = msdb.dbo.sp_add_jobschedule
            @job_id = @JobId,
            @name = @ScheduleName,
            @enabled = 1,
            @freq_type = 4,          -- Daily
            @freq_interval = 1,      -- Every day
            @freq_subday_type = 1,   -- Once per day
            @freq_subday_interval = 0,
            @active_start_date = @StartDate,
            @active_start_time = @StartTime;
        IF @ReturnCode <> 0
            THROW 51022, 'SQL Agent schedule creation failed.', 1;

        EXEC @ReturnCode = msdb.dbo.sp_add_jobserver
            @job_id = @JobId,
            @server_name = N'(LOCAL)';
        IF @ReturnCode <> 0
            THROW 51023, 'SQL Agent job-server registration failed.', 1;
    END
    ELSE
    BEGIN
        -- Refuse to modify an unrelated or manually redesigned job.
        IF NOT EXISTS
        (
            SELECT 1 FROM msdb.dbo.sysjobs
            WHERE job_id = @JobId AND description = @Description
        )
        OR (SELECT COUNT(*) FROM msdb.dbo.sysjobsteps WHERE job_id = @JobId) <> 1
        OR NOT EXISTS
        (
            SELECT 1 FROM msdb.dbo.sysjobsteps
            WHERE job_id = @JobId
              AND database_name = N'DPH_ORG'
              AND subsystem = N'TSQL'
              AND command = @Command
        )
            THROW 51024, 'Job name is already used by an unmanaged or changed job.', 1;

        IF (SELECT COUNT(*) FROM msdb.dbo.sysjobschedules WHERE job_id = @JobId) <> 1
            THROW 51025, 'Expected exactly one managed job schedule.', 1;

        SELECT @ScheduleId = s.schedule_id
        FROM msdb.dbo.sysschedules s
        JOIN msdb.dbo.sysjobschedules js ON js.schedule_id = s.schedule_id
        WHERE js.job_id = @JobId AND s.name = @ScheduleName;

        IF @ScheduleId IS NULL
           OR (SELECT COUNT(*) FROM msdb.dbo.sysjobschedules WHERE schedule_id = @ScheduleId) <> 1
            THROW 51026, 'Schedule is not managed by this script or is shared.', 1;

        EXEC @ReturnCode = msdb.dbo.sp_update_schedule
            @schedule_id = @ScheduleId,
            @enabled = 1,
            @freq_type = 4,
            @freq_interval = 1,
            @freq_subday_type = 1,
            @freq_subday_interval = 0,
            @active_start_date = @StartDate,
            @active_start_time = @StartTime;
        IF @ReturnCode <> 0
            THROW 51027, 'SQL Agent schedule update failed.', 1;

        EXEC @ReturnCode = msdb.dbo.sp_update_job
            @job_id = @JobId,
            @enabled = 1;
        IF @ReturnCode <> 0
            THROW 51028, 'SQL Agent job update failed.', 1;
    END;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT @@SERVERNAME AS ServerName,
       DB_NAME() AS DatabaseName,
       @JobName AS JobName,
       @RunAt AS DailyRunAt,
       N'Installed; no refresh executed during installation' AS Result;

-- Optional manual test, after approving full HR data replacement:
-- EXEC [sync].[RefreshFromDPH];
GO
