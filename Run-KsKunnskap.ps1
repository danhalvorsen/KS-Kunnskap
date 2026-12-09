[CmdletBinding()]
param(
	[ValidateSet('Development', 'Test', 'Production')]
	[string] $Environment = 'Production',

	[switch] $NoBuild
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = $PSScriptRoot
$projectPath = Join-Path $repositoryRoot 'KS-Kunnskap\KS-Kunnskap.csproj'
$localSettingsPath = Join-Path $repositoryRoot 'KS-Kunnskap\Configuration\appsettings.Local.json'

if (-not (Test-Path -LiteralPath $localSettingsPath -PathType Leaf)) {
	throw "Local configuration was not found. Copy 'KS-Kunnskap/Configuration/appsettings.Local.example.json' to 'appsettings.Local.json' and configure it."
}

try {
	Get-Content -LiteralPath $localSettingsPath -Raw | ConvertFrom-Json | Out-Null
}
catch {
	throw "Local configuration is not valid JSON: $localSettingsPath"
}

$installedSdks = & dotnet --list-sdks 2>$null
if ($LASTEXITCODE -ne 0 -or -not ($installedSdks -match '^10\.')) {
	throw 'The .NET 10 SDK is required. Install it before running the application.'
}

$previousEnvironment = $env:DOTNET_ENVIRONMENT
$env:DOTNET_ENVIRONMENT = $Environment

try {
	$arguments = @('run', '--project', $projectPath, '--no-launch-profile')
	if ($NoBuild) {
		$arguments += '--no-build'
	}

	Write-Host "Starting KS-Kunnskap in $Environment mode."
	& dotnet @arguments
	$exitCode = $LASTEXITCODE
}
finally {
	$env:DOTNET_ENVIRONMENT = $previousEnvironment
}

exit $exitCode
