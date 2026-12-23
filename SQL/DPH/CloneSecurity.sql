DECLARE @SourceDb sysname = N'DPH';
DECLARE @TargetDb sysname = N'DPH_ORG';

--DECLARE @Mode     nvarchar(10) = N'TRY'; -- TRY | APPLY
DECLARE @Mode nvarchar(10) = N'APPLY';

DROP TABLE IF EXISTS #SourceUsers;
DROP TABLE IF EXISTS #TargetUsers;
DROP TABLE IF EXISTS #SourceRoles;
DROP TABLE IF EXISTS #TargetRoles;
DROP TABLE IF EXISTS #Cmd;


IF DB_ID(@SourceDb) IS NULL OR DB_ID(@TargetDb) IS NULL
    THROW 50000, 'Source or target database does not exist.', 1;

IF @Mode NOT IN (N'TRY', N'APPLY')
    THROW 50001, 'Mode must be TRY or APPLY.', 1;

CREATE TABLE #SourceUsers (
    name sysname NOT NULL,
    type char(1) NOT NULL,
    default_schema_name sysname NULL
);

CREATE TABLE #TargetUsers (
    name sysname NOT NULL
);

CREATE TABLE #SourceRoles (
    role_name sysname NOT NULL,
    member_name sysname NOT NULL
);

CREATE TABLE #TargetRoles (
    role_name sysname NOT NULL,
    member_name sysname NOT NULL
);

CREATE TABLE #Cmd (
    step_no int IDENTITY(1,1) PRIMARY KEY,
    kind nvarchar(30) NOT NULL,
    command_text nvarchar(max) NOT NULL,
    is_warning bit NOT NULL DEFAULT(0)
);

DECLARE @sql nvarchar(max);

-- Source users
SET @sql = N'
INSERT #SourceUsers(name, type, default_schema_name)
SELECT p.name, p.type, p.default_schema_name
FROM ' + QUOTENAME(@SourceDb) + N'.sys.database_principals p
WHERE p.principal_id > 4
  AND p.type IN (''S'',''U'',''G'')
  AND p.name NOT IN (''dbo'',''guest'',''INFORMATION_SCHEMA'',''sys'');';
EXEC sys.sp_executesql @sql;

-- Target users
SET @sql = N'
INSERT #TargetUsers(name)
SELECT p.name
FROM ' + QUOTENAME(@TargetDb) + N'.sys.database_principals p
WHERE p.principal_id > 4;';
EXEC sys.sp_executesql @sql;

-- Source role memberships
SET @sql = N'
INSERT #SourceRoles(role_name, member_name)
SELECT rp.name, mp.name
FROM ' + QUOTENAME(@SourceDb) + N'.sys.database_role_members drm
JOIN ' + QUOTENAME(@SourceDb) + N'.sys.database_principals rp ON rp.principal_id = drm.role_principal_id
JOIN ' + QUOTENAME(@SourceDb) + N'.sys.database_principals mp ON mp.principal_id = drm.member_principal_id
WHERE rp.type = ''R''
  AND mp.name NOT IN (''dbo'',''guest'',''INFORMATION_SCHEMA'',''sys'');';
EXEC sys.sp_executesql @sql;

-- Target role memberships
SET @sql = N'
INSERT #TargetRoles(role_name, member_name)
SELECT rp.name, mp.name
FROM ' + QUOTENAME(@TargetDb) + N'.sys.database_role_members drm
JOIN ' + QUOTENAME(@TargetDb) + N'.sys.database_principals rp ON rp.principal_id = drm.role_principal_id
JOIN ' + QUOTENAME(@TargetDb) + N'.sys.database_principals mp ON mp.principal_id = drm.member_principal_id
WHERE rp.type = ''R'';';
EXEC sys.sp_executesql @sql;

-- 1) Missing users in target (create only when server login exists)
INSERT #Cmd(kind, command_text, is_warning)
SELECT
    N'CREATE_USER',
    N'USE ' + QUOTENAME(@TargetDb) + N'; CREATE USER ' + QUOTENAME(su.name) + N' FOR LOGIN ' + QUOTENAME(su.name)
      + CASE WHEN su.default_schema_name IS NOT NULL
             THEN N' WITH DEFAULT_SCHEMA = ' + QUOTENAME(su.default_schema_name)
             ELSE N'' END
      + N';',
    0
FROM #SourceUsers su
LEFT JOIN #TargetUsers tu ON tu.name = su.name
WHERE tu.name IS NULL
  AND EXISTS (SELECT 1 FROM master.sys.server_principals sp WHERE sp.name = su.name);

INSERT #Cmd(kind, command_text, is_warning)
SELECT
    N'WARN_MISSING_LOGIN',
    N'-- WARN: Missing server login for [' + su.name + N'] (user not created)',
    1
FROM #SourceUsers su
LEFT JOIN #TargetUsers tu ON tu.name = su.name
WHERE tu.name IS NULL
  AND NOT EXISTS (SELECT 1 FROM master.sys.server_principals sp WHERE sp.name = su.name);

-- 2) Missing role memberships in target
INSERT #Cmd(kind, command_text, is_warning)
SELECT
    N'ADD_ROLE_MEMBER',
    N'USE ' + QUOTENAME(@TargetDb) + N'; ' +
    N'IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N''' + REPLACE(sr.member_name,'''','''''') + N''') ' +
    N'AND EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N''' + REPLACE(sr.role_name,'''','''''') + N''' AND type = ''R'') ' +
    N'ALTER ROLE ' + QUOTENAME(sr.role_name) + N' ADD MEMBER ' + QUOTENAME(sr.member_name) + N';',
    0
FROM #SourceRoles sr
LEFT JOIN #TargetRoles tr
    ON tr.role_name = sr.role_name
   AND tr.member_name = sr.member_name
WHERE tr.role_name IS NULL;

-- Output / Execute
IF @Mode = N'TRY'
BEGIN
    SELECT step_no, kind, command_text, is_warning
    FROM #Cmd
    ORDER BY step_no;
END
ELSE
BEGIN
    DECLARE @cmd nvarchar(max), @kind nvarchar(30), @warn bit;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT command_text, kind, is_warning
        FROM #Cmd
        ORDER BY step_no;

    OPEN c;
    FETCH NEXT FROM c INTO @cmd, @kind, @warn;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF @warn = 1
            PRINT @cmd;
        ELSE
            EXEC sys.sp_executesql @cmd;

        FETCH NEXT FROM c INTO @cmd, @kind, @warn;
    END

    CLOSE c;
    DEALLOCATE c;

    SELECT N'APPLY complete' AS Result, COUNT(*) AS TotalStatements
    FROM #Cmd
    WHERE is_warning = 0;
END

 