#requires -Version 7.2
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($RepositoryRoot)
$utf8 = [Text.UTF8Encoding]::new($false)
$oldName = 'Platform.Integrations.KsFiks'
$newName = 'Platform.Security.KsFiks'
$oldRelative = "Libraries/$oldName"
$newRelative = "Libraries/$newName"
$solutionRelative = 'KS-Kunnskap.slnx'
$skipDirectories = @('.git', '.vs', '.idea', '.vscode', 'bin', 'obj', 'artifacts', 'TestResults', 'node_modules')
$sourceExtensions = @('.cs', '.csproj', '.slnx', '.sln', '.props', '.targets', '.md', '.xml', '.fsproj', '.vbproj', '.fs', '.vb')
$relocations = [ordered]@{
    'Configuration/FiksIntegrationOptions.cs' = 'Configuration/FiksIntegrationOptions.cs'
    'Configuration/FiksIntegrationOptionsValidator.cs' = 'Configuration/FiksIntegrationOptionsValidator.cs'
    'Authentication/FiksIntegrationCredentialsProvider.cs' = 'Authorization/FiksIntegrationCredentialsProvider.cs'
    'Authentication/IFiksIntegrationCredentialsProvider.cs' = 'Authorization/IFiksIntegrationCredentialsProvider.cs'
    'Authentication/KsRequestHeaders.cs' = 'Protocol/KsRequestHeaders.cs'
    'Configuration/KsServiceEnvironment.cs' = 'Configuration/KsServiceEnvironment.cs'
    'Authentication/KsFiksScopes.cs' = 'Protocol/KsFiksScopes.cs'
    'Authentication/KsFiksAuthenticationHandler.cs' = 'Authentication/KsFiksAuthenticationHandler.cs'
    'Composition/ServiceCollectionExtensions.cs' = 'Composition/ServiceCollectionExtensions.cs'
    "$oldName.csproj" = "$newName.csproj"
}
$configExtension = @'
using Microsoft.Extensions.Configuration;

namespace Platform.Security.KsFiks;

public static class ConfigurationExtensions
{
    public static IConfigurationSection GetFiksIntegrationSection(this IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        return configuration.GetSection(FiksIntegrationOptions.SectionName);
    }
}
'@

function Resolve-RepoPath([string]$Relative) {
    $path = [IO.Path]::GetFullPath([IO.Path]::Combine($root, $Relative))
    $back = [IO.Path]::GetRelativePath($root, $path)
    if ($back -eq '..' -or $back.StartsWith('..' + [IO.Path]::DirectorySeparatorChar) -or [IO.Path]::IsPathRooted($back)) {
        throw "Path escapes repository: $Relative"
    }
    $cursor = $path
    while ($cursor -ne $root) {
        if ((Test-Path -LiteralPath $cursor) -and ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Reparse point is not supported: $Relative"
        }
        $cursor = [IO.Path]::GetDirectoryName($cursor)
    }
    return $path
}
function Get-SourceFiles([string]$Directory) {
    foreach ($entry in Get-ChildItem -LiteralPath $Directory -Force) {
        if ($entry.PSIsContainer -and $entry.Name -in $skipDirectories) { continue }
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Unexpected reparse point: $($entry.FullName)"
        }
        if ($entry.PSIsContainer) { Get-SourceFiles $entry.FullName }
        else { $entry }
    }
}
function Get-Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Write-Text([string]$Path, [string]$Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Text, $utf8)
}
function Invoke-Dotnet([string[]]$Arguments) {
    Write-Host ('dotnet ' + ($Arguments -join ' '))
    & dotnet @Arguments
    if ($LASTEXITCODE -ne 0) { throw "dotnet command failed ($LASTEXITCODE): $($Arguments[0])" }
}
function Convert-SecurityReference([string]$Text) {
    return $Text.Replace($oldName, $newName).Replace('configuration.GetSection(FiksIntegrationOptions.SectionName)', 'configuration.GetFiksIntegrationSection()')
}

if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw 'Repository root does not exist.' }
if ((Get-Item -LiteralPath $root -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Repository root must not be a reparse point.' }
$solution = Resolve-RepoPath $solutionRelative
if (-not (Test-Path -LiteralPath $solution -PathType Leaf)) { throw 'Run from the KS-Kunnskap repository root.' }
$oldDirectory = Resolve-RepoPath $oldRelative
$newDirectory = Resolve-RepoPath $newRelative
$solutionXml = [xml]::new()
$solutionXml.XmlResolver = $null
$solutionXml.Load($solution)
if ($solutionXml.DocumentElement.Name -ne 'Solution') { throw 'Unsupported solution XML.' }
$solutionProjects = @($solutionXml.SelectNodes('//Project[@Path]') | ForEach-Object { $_.GetAttribute('Path').Replace('\','/') })
$oldProject = "$oldRelative/$oldName.csproj"
$newProject = "$newRelative/$newName.csproj"
if (-not (Test-Path -LiteralPath $oldDirectory -PathType Container)) {
    if ((Test-Path -LiteralPath (Resolve-RepoPath $newProject) -PathType Leaf) -and $solutionProjects -contains $newProject -and $solutionProjects -notcontains $oldProject) {
        Write-Host 'Platform.Security.KsFiks already registered. No changes made.'
        return
    }
    throw 'Previous migration not detected. Use Update-KsKunnskapArchitecture-v2.ps1 on the original repository.'
}
if ((Test-Path -LiteralPath $newDirectory) -or $solutionProjects -contains $newProject) { throw 'Destination already exists; no changes made.' }
if (@($solutionProjects | Where-Object { $_ -ceq $oldProject }).Count -ne 1) { throw 'Expected exactly one legacy Fiks project in the solution.' }

# The previous migration generated nine source files and one project file. Fail
# closed if additional files are present; do not discard unknown user work.
$oldSourceFiles = @(Get-SourceFiles $oldDirectory)
foreach ($entry in $oldSourceFiles) {
    $relative = [IO.Path]::GetRelativePath($oldDirectory, $entry.FullName).Replace('\','/')
    if (-not $relocations.Contains($relative)) { throw "Unexpected file in legacy Fiks project: $relative. No changes made." }
}
$newFiles = [ordered]@{}
$oldHashes = [ordered]@{}
foreach ($entry in $relocations.GetEnumerator()) {
    $source = Resolve-RepoPath "$oldRelative/$($entry.Key)"
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Missing legacy file: $($entry.Key)" }
    $oldHashes[$entry.Key] = Get-Hash $source
    $newFiles[$entry.Value] = Convert-SecurityReference ([IO.File]::ReadAllText($source))
}
$newFiles['Composition/ConfigurationExtensions.cs'] = $configExtension + "`n"

# Update consumers and solution metadata by exact name, without modifying JSON
# configuration, generated output, credentials, unrelated source or scripts.
$updates = [ordered]@{}
$hashes = [ordered]@{}
foreach ($entry in Get-SourceFiles $root) {
    $relative = [IO.Path]::GetRelativePath($root, $entry.FullName).Replace('\','/')
    if ($relative.StartsWith($oldRelative + '/', [StringComparison]::OrdinalIgnoreCase)) { continue }
    if ($entry.Extension -notin $sourceExtensions) { continue }
    $text = [IO.File]::ReadAllText($entry.FullName)
    if (-not $text.Contains($oldName, [StringComparison]::Ordinal)) {
        if ($text.Contains($oldName, [StringComparison]::OrdinalIgnoreCase)) { throw "Noncanonical legacy reference: $relative" }
        continue
    }
    $hashes[$relative] = Get-Hash $entry.FullName
    $updates[$relative] = Convert-SecurityReference $text
}
if (-not $updates.Contains($solutionRelative)) { throw 'Solution update missing.' }
foreach ($entry in $updates.GetEnumerator()) { Write-Host "UPDATE $($entry.Key)" }
foreach ($entry in $newFiles.GetEnumerator()) { Write-Host "CREATE $newRelative/$($entry.Key)" }
Write-Host "REMOVE $oldRelative (backup retained)"
Write-Host 'VERIFY dotnet restore, build and test (live Maskinporten test disabled).'
if (-not $Apply) { Write-Host 'Preview only. Add -Apply to execute.'; return }
if (-not $PSCmdlet.ShouldProcess($root, 'Replace legacy Fiks integration project with the Fiks security project')) { return }
if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw '.NET 10 SDK is required.' }
$sdk = (& dotnet --version | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0 -or $sdk -notmatch '^10\.') { throw "Expected .NET 10 SDK; detected: $sdk" }

$artifactRoot = Resolve-RepoPath 'artifacts'
[void][IO.Directory]::CreateDirectory($artifactRoot)
$lock = [IO.File]::Open((Join-Path $artifactRoot 'maskinporten-migration.lock'), [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
$backup = Join-Path $artifactRoot ('ksfiks-security-migration-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N'))
$backupOld = Join-Path $backup $oldRelative
$modified = [Collections.Generic.List[string]]::new()
$oldMoved = $false
$newCreated = $false
$locationChanged = $false
$liveVariable = 'KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS'
$previousLive = [Environment]::GetEnvironmentVariable($liveVariable, 'Process')
try {
    if (Test-Path -LiteralPath $newDirectory) { throw 'Destination changed after preview.' }
    foreach ($entry in $oldHashes.GetEnumerator()) {
        if ((Get-Hash (Resolve-RepoPath "$oldRelative/$($entry.Key)")) -ne $entry.Value) { throw "Legacy source changed: $($entry.Key)" }
    }
    foreach ($entry in Get-SourceFiles $oldDirectory) {
        $relative = [IO.Path]::GetRelativePath($oldDirectory, $entry.FullName).Replace('\','/')
        if (-not $relocations.Contains($relative)) { throw "Unexpected legacy file: $relative" }
    }
    foreach ($entry in $updates.GetEnumerator()) {
        $path = Resolve-RepoPath $entry.Key
        if ((Get-Hash $path) -ne $hashes[$entry.Key]) { throw "Consumer changed after preview: $($entry.Key)" }
        $copy = Join-Path $backup $entry.Key
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy))
        [IO.File]::Copy($path, $copy, $false)
        if ((Get-Hash $copy) -ne $hashes[$entry.Key]) { throw "Backup verification failed: $($entry.Key)" }
    }
    Write-Host "Backup: $backup"
    [void][IO.Directory]::CreateDirectory($newDirectory)
    $newCreated = $true
    foreach ($entry in $newFiles.GetEnumerator()) {
        Write-Text (Resolve-RepoPath "$newRelative/$($entry.Key)") $entry.Value
    }
    foreach ($entry in $updates.GetEnumerator()) {
        $path = Resolve-RepoPath $entry.Key
        if ((Get-Hash $path) -ne $hashes[$entry.Key]) { throw "Consumer changed during migration: $($entry.Key)" }
        $modified.Add($entry.Key)
        Write-Text $path $entry.Value
    }
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($backupOld))
    [IO.Directory]::Move($oldDirectory, $backupOld)
    $oldMoved = $true
    Push-Location -LiteralPath $root
    $locationChanged = $true
    [Environment]::SetEnvironmentVariable($liveVariable, 'false', 'Process')
    Invoke-Dotnet @('restore', $solution)
    Invoke-Dotnet @('build', $solution, '--no-restore')
    Invoke-Dotnet @('test', $solution, '--no-build', '--no-restore')
    Write-Host 'Migration completed. Platform.Security.KsFiks is the active project.' -ForegroundColor Green
    Write-Host "Backup retained: $backup"
} catch {
    $failure = $_
    $rollbackErrors = [Collections.Generic.List[string]]::new()
    foreach ($relative in $modified) {
        try { [IO.File]::Copy((Join-Path $backup $relative), (Resolve-RepoPath $relative), $true) }
        catch { $rollbackErrors.Add("Could not restore $relative") }
    }
    if ($oldMoved) {
        try { [IO.Directory]::Move($backupOld, $oldDirectory) }
        catch { $rollbackErrors.Add("Could not restore $oldRelative") }
    }
    if ($newCreated) {
        try { Remove-Item -LiteralPath $newDirectory -Recurse -Force }
        catch { $rollbackErrors.Add("Could not remove $newRelative") }
    }
    if ($rollbackErrors.Count -gt 0) { Write-Warning ($rollbackErrors -join '; ') }
    Write-Warning "Migration failed. Backup: $backup. Build output may need cleaning after rollback."
    throw $failure
} finally {
    [Environment]::SetEnvironmentVariable($liveVariable, $previousLive, 'Process')
    if ($locationChanged) { Pop-Location }
    $lock.Dispose()
}
