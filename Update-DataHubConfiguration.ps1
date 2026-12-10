#Requires -Version 7.0

[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$RepositoryRoot = (Split-Path $PSScriptRoot -Parent)
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$configurationDirectory = Join-Path `
    $RepositoryRoot 'KS-Kunnskap\Configuration'

$configurationFiles = @(
    'appsettings.json'
    'appsettings.Development.json'
    'appsettings.Test.json'
    'appsettings.Production.json'
    'appsettings.Local.example.json'
)

$requiredSections = [ordered]@{
    ConnectionStrings = [ordered]@{
        DataHub = ''
    }
    DataHub = [ordered]@{
        OrganizationClient = ''
        EmploymentCompany = ''
        UserIdSource = ''
    }
}

function Add-MissingConfiguration {
    param(
        [System.Collections.IDictionary]$Configuration,
        [System.Collections.IDictionary]$RequiredSections
    )

    $changed = $false

    foreach ($sectionName in $RequiredSections.Keys) {

        if (-not $Configuration.Contains($sectionName)) {
            $Configuration[$sectionName] = [ordered]@{}
            $changed = $true
        }

        $section = $Configuration[$sectionName]

        if ($section -isnot [System.Collections.IDictionary]) {
            throw "Invalid configuration section: $sectionName"
        }

        foreach ($propertyName in $RequiredSections[$sectionName].Keys) {

            if (-not $section.Contains($propertyName)) {

                $section[$propertyName] =
                    $RequiredSections[$sectionName][$propertyName]

                $changed = $true
            }
        }
    }

    return $changed
}

$updates = @(
    foreach ($fileName in $configurationFiles) {

        $filePath = Join-Path $configurationDirectory $fileName

        if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
            throw "Configuration file not found: $filePath"
        }

        $configuration = Get-Content `
            -LiteralPath $filePath `
            -Raw |
            ConvertFrom-Json -AsHashtable

        if ($configuration -isnot [System.Collections.IDictionary]) {
            throw "Invalid configuration object: $filePath"
        }

        $changed = Add-MissingConfiguration `
            -Configuration $configuration `
            -RequiredSections $requiredSections

        if (-not $changed) {
            Write-Host "UNCHANGED $fileName" -ForegroundColor DarkGray
            continue
        }

        $json = $configuration | ConvertTo-Json -Depth 100

        # Validate generated JSON before writing any files.
        $null = $json | ConvertFrom-Json -AsHashtable

        [PSCustomObject]@{
            Path = $filePath
            Name = $fileName
            Content = $json + [Environment]::NewLine
        }
    }
)

foreach ($update in $updates) {

    if ($PSCmdlet.ShouldProcess(
        $update.Path,
        'Add missing DataHub configuration'
    )) {

        $temporaryPath = '{0}.{1}.tmp' -f `
            $update.Path, [Guid]::NewGuid().ToString('N')

        try {
            [System.IO.File]::WriteAllText(
                $temporaryPath,
                $update.Content,
                [System.Text.UTF8Encoding]::new($false)
            )

            [System.IO.File]::Move(
                $temporaryPath,
                $update.Path,
                $true
            )

            Write-Host "UPDATED $($update.Name)" -ForegroundColor Green
        }
        finally {
            if (Test-Path -LiteralPath $temporaryPath) {
                Remove-Item -LiteralPath $temporaryPath -Force
            }
        }
    }
}

Write-Host 'Configuration update completed.'