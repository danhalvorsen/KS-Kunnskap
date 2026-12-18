#requires -Version 5.1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$bootstrapRoot = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $bootstrapRoot '.env'
$rootKey = 'ROOT'
$connectionStringKey = 'KS_KUNNSKAP_ConnectionStrings__DataHub'
$outputPathKey = 'KS_KUNNSKAP_DataHub__SchemaOutputPath'

if (-not (Test-Path -LiteralPath $envPath -PathType Leaf)) {
    throw 'Missing .env in the parent directory of Scripts. Create it from .env.example.'
}

$envLines = Get-Content -LiteralPath $envPath -Encoding UTF8

function Get-RequiredEnvironmentValue {
    param([string]$Key)

    $pattern = '^\s*' + [regex]::Escape($Key) + '\s*=\s*(.*)$'
    $values = @(
        foreach ($line in $envLines) {
            if ($line -cmatch $pattern) {
                $Matches[1].Trim()
            }
        }
    )

    if ($values.Count -ne 1) {
        throw "Expected exactly one $Key entry in .env."
    }

    $value = [string]$values[0]
    if ($value.StartsWith('"') -or $value.StartsWith("'")) {
        if ($value.Length -lt 2 -or $value[0] -ne $value[$value.Length - 1]) {
            throw "Invalid quoted value for $Key in .env."
        }
        $value = $value.Substring(1, $value.Length - 2)
    }
    if ([string]::IsNullOrWhiteSpace($value)) {
        throw "Missing value for $Key in .env."
    }
    return $value
}

$rootValue = Get-RequiredEnvironmentValue -Key $rootKey
if ($rootValue -notmatch '^(?:[A-Za-z]:[\\/]|[\\/]{2}[^\\/]+[\\/][^\\/]+(?:[\\/]|$))') {
    throw 'ROOT must be a fully qualified Windows path.'
}
$repositoryRoot = [System.IO.Path]::GetFullPath($rootValue)
if (-not (Test-Path -LiteralPath $repositoryRoot -PathType Container)) {
    throw 'Configured ROOT directory does not exist.'
}

$connectionString = Get-RequiredEnvironmentValue -Key $connectionStringKey
$configuredOutputPath = Get-RequiredEnvironmentValue -Key $outputPathKey
$configuredOutputPath = $configuredOutputPath.Replace('%ROOT%', $repositoryRoot)
if ($configuredOutputPath -match '%[^%]+%') {
    throw "Unresolved variable reference in $outputPathKey."
}

if ([System.IO.Path]::IsPathRooted($configuredOutputPath)) {
    # Reject Windows drive-relative and current-drive-rooted paths.
    if ($configuredOutputPath -notmatch '^(?:[A-Za-z]:[\\/]|[\\/]{2})') {
        throw "$outputPathKey must be a fully qualified absolute path or a repository-relative path."
    }
    $OutputPath = [System.IO.Path]::GetFullPath($configuredOutputPath)
}
else {
    $OutputPath = [System.IO.Path]::GetFullPath(
        (Join-Path $repositoryRoot $configuredOutputPath))
}

if ([System.IO.Path]::GetExtension($OutputPath) -ine '.json' -or
    (Test-Path -LiteralPath $OutputPath -PathType Container)) {
    throw "$outputPathKey must identify a JSON file."
}

Add-Type -AssemblyName System.Data

try {
    $settings = [System.Data.SqlClient.SqlConnectionStringBuilder]::new($connectionString)
}
catch {
    throw 'Invalid DataHub connection string in .env.'
}

$Database = [string]$settings['Initial Catalog']
if ([string]::IsNullOrWhiteSpace([string]$settings['Data Source']) -or
    [string]::IsNullOrWhiteSpace($Database)) {
    throw 'DataHub connection string must specify Data Source and Initial Catalog.'
}
if (-not [bool]$settings['Integrated Security']) {
    throw 'DataHub schema export requires Windows Integrated Security.'
}

$query = @'
SET NOCOUNT ON;
DECLARE @schema nvarchar(max);
SET @schema = (
SELECT DB_NAME() AS DatabaseName,
    JSON_QUERY((
        SELECT s.name AS [Schema], o.name AS [Name], o.type_desc AS ObjectType,
            JSON_QUERY((
                SELECT c.column_id AS Ordinal, c.name AS ColumnName,
                    SCHEMA_NAME(t.schema_id) AS TypeSchema, t.name AS DataType,
                    c.max_length AS MaxLength, c.precision AS [Precision], c.scale AS Scale,
                    c.is_nullable AS IsNullable, c.is_identity AS IsIdentity,
                    c.is_computed AS IsComputed, c.collation_name AS Collation,
                    dc.definition AS DefaultValue, cc.definition AS ComputedExpression
                FROM sys.columns c
                JOIN sys.types t ON c.user_type_id = t.user_type_id
                LEFT JOIN sys.default_constraints dc ON c.default_object_id = dc.object_id
                LEFT JOIN sys.computed_columns cc ON c.object_id = cc.object_id AND c.column_id = cc.column_id
                WHERE c.object_id = o.object_id
                ORDER BY c.column_id
                FOR JSON PATH, INCLUDE_NULL_VALUES
            )) AS [Columns],
            JSON_QUERY((
                SELECT kc.name AS ConstraintName, kc.type_desc AS ConstraintType,
                    c.name AS ColumnName, ic.key_ordinal AS Ordinal
                FROM sys.key_constraints kc
                JOIN sys.index_columns ic ON kc.parent_object_id = ic.object_id AND kc.unique_index_id = ic.index_id
                JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
                WHERE kc.parent_object_id = o.object_id AND ic.key_ordinal > 0
                ORDER BY kc.name, ic.key_ordinal
                FOR JSON PATH
            )) AS [Keys],
            JSON_QUERY((
                SELECT fk.name AS ConstraintName, rs.name AS TargetSchema, rt.name AS TargetTable,
                    fk.delete_referential_action_desc AS OnDelete, fk.update_referential_action_desc AS OnUpdate,
                    JSON_QUERY((
                        SELECT pc.name AS SourceColumn, rc.name AS TargetColumn, fkc.constraint_column_id AS Ordinal
                        FROM sys.foreign_key_columns fkc
                        JOIN sys.columns pc ON fkc.parent_object_id = pc.object_id AND fkc.parent_column_id = pc.column_id
                        JOIN sys.columns rc ON fkc.referenced_object_id = rc.object_id AND fkc.referenced_column_id = rc.column_id
                        WHERE fkc.constraint_object_id = fk.object_id
                        ORDER BY fkc.constraint_column_id
                        FOR JSON PATH
                    )) AS ColumnMappings
                FROM sys.foreign_keys fk
                JOIN sys.tables rt ON fk.referenced_object_id = rt.object_id
                JOIN sys.schemas rs ON rt.schema_id = rs.schema_id
                WHERE fk.parent_object_id = o.object_id
                ORDER BY fk.name
                FOR JSON PATH
            )) AS ForeignKeys,
            JSON_QUERY((
                SELECT i.name AS IndexName, i.type_desc AS IndexType, i.is_unique AS IsUnique,
                    i.is_primary_key AS IsPrimaryKey, i.is_disabled AS IsDisabled, i.filter_definition AS FilterDefinition,
                    JSON_QUERY((
                        SELECT c.name AS ColumnName, ic.key_ordinal AS Ordinal,
                            ic.is_descending_key AS IsDescending, ic.is_included_column AS IsIncluded
                        FROM sys.index_columns ic
                        JOIN sys.columns c ON ic.object_id = c.object_id AND ic.column_id = c.column_id
                        WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
                        ORDER BY ic.index_column_id
                        FOR JSON PATH
                    )) AS [Columns]
                FROM sys.indexes i
                WHERE i.object_id = o.object_id AND i.index_id > 0 AND i.is_hypothetical = 0
                ORDER BY i.index_id
                FOR JSON PATH, INCLUDE_NULL_VALUES
            )) AS Indexes,
            JSON_QUERY((
                SELECT ck.name AS ConstraintName, ck.definition AS [Definition], ck.is_disabled AS IsDisabled
                FROM sys.check_constraints ck
                WHERE ck.parent_object_id = o.object_id
                ORDER BY ck.name
                FOR JSON PATH
            )) AS CheckConstraints,
            OBJECT_DEFINITION(o.object_id) AS [Definition]
        FROM sys.objects o
        JOIN sys.schemas s ON o.schema_id = s.schema_id
        WHERE o.type IN ('U','V') AND o.is_ms_shipped = 0
        ORDER BY s.name, o.name
        FOR JSON PATH, INCLUDE_NULL_VALUES
    )) AS DatabaseObjects
FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
);
SELECT @schema;
'@

$connection = [System.Data.SqlClient.SqlConnection]::new($connectionString)
try {
    $connection.Open()
    $command = $connection.CreateCommand()
    try {
        $command.CommandText = $query
        $command.CommandTimeout = 120
        $json = $command.ExecuteScalar()
    }
    finally {
        $command.Dispose()
    }
}
finally {
    $connection.Dispose()
}

if ($json -isnot [string] -or [string]::IsNullOrWhiteSpace($json)) {
    throw 'SQL Server returned no schema JSON.'
}
$schema = ConvertFrom-Json -InputObject $json -ErrorAction Stop
if ($schema.DatabaseName -ne $Database -or @($schema.DatabaseObjects).Count -eq 0) {
    throw 'Unexpected database name or empty schema.'
}

$fullPath = $OutputPath
$null = [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($fullPath))
[System.IO.File]::WriteAllText($fullPath, $json, [System.Text.UTF8Encoding]::new($false))
Write-Host "Exported schema: $fullPath"
$schema.DatabaseObjects | Group-Object ObjectType | Select-Object Name, Count
Get-Item -LiteralPath $fullPath | Select-Object Name, Length, FullName
