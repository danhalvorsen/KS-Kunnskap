#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$OutputPath = 'repo-concat.txt',
    [ValidateNotNullOrEmpty()]
    [string[]]$Configuration = @('Debug')
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$location = Get-Location
if ($location.Provider.Name -ne 'FileSystem') {
    throw 'Run concat.ps1 from a filesystem directory.'
}
$repoRoot = [System.IO.Path]::GetFullPath($location.ProviderPath)
$outputFullPath = [System.IO.Path]::GetFullPath($OutputPath, $repoRoot)
$pathComparer = if ($IsWindows) {
    [StringComparer]::OrdinalIgnoreCase
} else {
    [StringComparer]::Ordinal
}

$excludedDirectories = @(
    '.git', '.hg', '.svn', '.vs', '.next', '.nuxt', '.output', '.turbo',
    '.cache', '.vite', '.pnpm', '.pnpm-store', '.vercel', '.netlify',
    '.angular', '.svelte-kit', '.serverless', 'node_modules', 'dist',
    'dist-ssr', 'build', 'coverage', 'vendor', 'bin', 'obj', 'tmp', 'temp',
    'playwright-report', 'test-results', 'TestResults', 'artifacts'
)
$includedExtensions = @(
    '.astro', '.bat', '.c', '.cc', '.cjs', '.conf', '.config', '.cpp', '.cs',
    '.css', '.cts', '.dart', '.ex', '.exs', '.go', '.graphql', '.gradle',
    '.gql', '.h', '.hcl', '.hpp', '.html', '.ini', '.java', '.js', '.jsx',
    '.json', '.kt', '.kts', '.md', '.mjs', '.mts', '.php', '.properties',
    '.proto', '.ps1', '.psm1', '.py', '.rb', '.rs', '.scss', '.sh', '.sql',
    '.swift', '.svelte', '.tf', '.tfvars', '.toml', '.ts', '.tsx', '.txt',
    '.vue', '.xml', '.yaml', '.yml',
    '.csproj', '.fsproj', '.vbproj', '.proj', '.props', '.targets',
    '.sln', '.slnx', '.slnf', '.fs', '.fsi', '.vb', '.razor', '.cshtml',
    '.resx', '.xaml', '.xsd', '.psd1'
)
$includedFileNames = @(
    '.dockerignore', '.editorconfig', '.gitattributes', '.gitignore', '.npmrc',
    '.nvmrc', '.prettierignore', '.env.example', '.env.sample', '.babelrc',
    '.eslintrc', '.prettierrc', '.stylelintrc', '.postcssrc', 'Dockerfile',
    'GNUmakefile', 'Makefile', 'CMakeLists.txt', 'Justfile', 'LICENSE',
    'NOTICE', 'Procfile', 'Brewfile', 'Gemfile', 'Rakefile', 'Vagrantfile'
)
$excludedFileNames = @(
    'pnpm-lock.yaml', 'package-lock.json', 'yarn.lock', 'bun.lock', 'bun.lockb'
)
$projectExtensions = @('.csproj', '.fsproj', '.vbproj', '.proj')
$solutionExtensions = @('.sln', '.slnx')

$files = [System.Collections.Generic.HashSet[string]]::new($pathComparer)
$scannedDirectories = [System.Collections.Generic.HashSet[string]]::new($pathComparer)
$knownProjects = [System.Collections.Generic.HashSet[string]]::new($pathComparer)
$pendingProjects = [System.Collections.Generic.Queue[string]]::new()
$externalProjectDirectories = [System.Collections.Generic.HashSet[string]]::new($pathComparer)

function Add-SourceFile {
    param([string]$Path)
    if (-not $pathComparer.Equals($Path, $outputFullPath)) {
        [void]$files.Add($Path)
    }
}

function Resolve-SourcePath {
    param([string]$Path, [string]$BaseDirectory)
    $separator = [string][System.IO.Path]::DirectorySeparatorChar
    $normalized = $Path.Replace('\', $separator).Replace('/', $separator)
    return [System.IO.Path]::GetFullPath($normalized, $BaseDirectory)
}

function Test-InsideRepository {
    param([string]$Path)
    $relative = [System.IO.Path]::GetRelativePath($repoRoot, $Path)
    $parentPrefix = '..' + [System.IO.Path]::DirectorySeparatorChar
    return (-not [System.IO.Path]::IsPathRooted($relative)) -and
        $relative -ne '..' -and
        (-not $relative.StartsWith($parentPrefix, [StringComparison]::Ordinal))
}

function Add-Project {
    param([string]$Path, [string]$ReferencedBy)
    if (-not [System.IO.File]::Exists($Path)) {
        throw "Project not found: '$Path' (referenced by '$ReferencedBy')."
    }
    if ($knownProjects.Add($Path)) {
        $pendingProjects.Enqueue($Path)
        Add-SourceFile -Path $Path
    }
}

function Add-DirectoryFiles {
    param([string]$Directory, [switch]$DiscoverRootProjects)
    $directories = [System.Collections.Generic.Stack[string]]::new()
    $directories.Push($Directory)

    while ($directories.Count -gt 0) {
        $current = $directories.Pop()
        if (-not $scannedDirectories.Add($current)) { continue }

        foreach ($entry in Get-ChildItem -LiteralPath $current -Force) {
            if ($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                continue
            }
            if ($entry.PSIsContainer) {
                if ($excludedDirectories -notcontains $entry.Name) {
                    $directories.Push($entry.FullName)
                }
                continue
            }
            if ($excludedFileNames -contains $entry.Name) { continue }
            if (($includedExtensions -contains $entry.Extension) -or
                ($includedFileNames -contains $entry.Name)) {
                Add-SourceFile -Path $entry.FullName
            }
            if ($DiscoverRootProjects -and ($projectExtensions -contains $entry.Extension)) {
                Add-Project -Path $entry.FullName -ReferencedBy $repoRoot
            }
        }
    }
}

function Get-SolutionProjects {
    param([string]$SolutionPath)
    $directory = [System.IO.Path]::GetDirectoryName($SolutionPath)
    if ([System.IO.Path]::GetExtension($SolutionPath) -eq '.slnx') {
        $document = [System.Xml.XmlDocument]::new()
        $document.XmlResolver = $null
        $document.Load($SolutionPath)
        foreach ($node in $document.SelectNodes("//*[local-name()='Project'][@Path]")) {
            $path = $node.GetAttribute('Path')
            if ($projectExtensions -contains [System.IO.Path]::GetExtension($path)) {
                Resolve-SourcePath -Path $path -BaseDirectory $directory
            }
        }
        return
    }

    foreach ($line in [System.IO.File]::ReadLines($SolutionPath)) {
        if ($line -match '^\s*Project\("[^"]+"\)\s*=\s*"[^"]*"\s*,\s*"(?<path>[^"]+)"\s*,') {
            $path = $Matches['path']
            if ($projectExtensions -contains [System.IO.Path]::GetExtension($path)) {
                Resolve-SourcePath -Path $path -BaseDirectory $directory
            }
        }
    }
}

function Invoke-ProjectEvaluation {
    param([string]$ProjectPath, [string]$BuildConfiguration, [string]$TargetFramework)

    $arguments = @(
        'msbuild', $ProjectPath, '-nologo', '-verbosity:quiet',
        '-getProperty:TargetFrameworks', '-getItem:ProjectReference',
        "-property:Configuration=$BuildConfiguration"
    )
    if ($TargetFramework) { $arguments += "-property:TargetFramework=$TargetFramework" }

    Push-Location -LiteralPath ([System.IO.Path]::GetDirectoryName($ProjectPath))
    try {
        $result = & dotnet @arguments 2>&1
        $exitCode = $LASTEXITCODE
        $response = $result -join "`n"
        if ($exitCode -ne 0) {
            throw "MSBuild evaluation failed for '$ProjectPath' (exit $exitCode):`n$response"
        }
        try {
            return (ConvertFrom-Json -InputObject $response -ErrorAction Stop)
        } catch {
            throw "Invalid MSBuild JSON for '$ProjectPath':`n$response"
        }
    } finally {
        Pop-Location
    }
}

function Add-EvaluatedProjectReferences {
    param([object]$Evaluation, [string]$ProjectPath)
    if ($null -eq $Evaluation.Items -or
        $null -eq $Evaluation.Items.PSObject.Properties['ProjectReference']) {
        throw "MSBuild did not return ProjectReference items for '$ProjectPath'."
    }
    foreach ($reference in $Evaluation.Items.ProjectReference) {
        if ([string]::IsNullOrWhiteSpace($reference.FullPath)) {
            throw "MSBuild returned a project reference without FullPath in '$ProjectPath'."
        }
        $path = Resolve-SourcePath -Path $reference.FullPath `
            -BaseDirectory ([System.IO.Path]::GetDirectoryName($ProjectPath))
        Add-Project -Path $path -ReferencedBy $ProjectPath
    }
}

# Phase 1: discover local files and projects, including all local solutions.
Add-DirectoryFiles -Directory $repoRoot -DiscoverRootProjects
$solutions = @($files | Where-Object {
    $solutionExtensions -contains [System.IO.Path]::GetExtension($_)
} | Sort-Object)
foreach ($solution in $solutions) {
    foreach ($project in Get-SolutionProjects -SolutionPath $solution) {
        Add-Project -Path $project -ReferencedBy $solution
    }
}

# Phase 2: traverse evaluated ProjectReference edges and include external folders.
if ($pendingProjects.Count -gt 0) {
    Get-Command dotnet -CommandType Application -ErrorAction Stop | Out-Null
}
while ($pendingProjects.Count -gt 0) {
    $project = $pendingProjects.Dequeue()
    $directory = [System.IO.Path]::GetDirectoryName($project)
    if (-not (Test-InsideRepository -Path $project)) {
        if ($externalProjectDirectories.Add($directory)) {
            Write-Verbose "Including external project directory: $directory"
            Add-DirectoryFiles -Directory $directory
        }
    }
    foreach ($config in $Configuration) {
        $evaluation = Invoke-ProjectEvaluation -ProjectPath $project -BuildConfiguration $config
        Add-EvaluatedProjectReferences -Evaluation $evaluation -ProjectPath $project

        foreach ($framework in ($evaluation.Properties.TargetFrameworks -split ';')) {
            if ([string]::IsNullOrWhiteSpace($framework)) { continue }
            $inner = Invoke-ProjectEvaluation -ProjectPath $project `
                -BuildConfiguration $config -TargetFramework $framework.Trim()
            Add-EvaluatedProjectReferences -Evaluation $inner -ProjectPath $project
        }
    }
}

# Phase 3: write one deterministic index and content dump, with ../ for external files.
$orderedFiles = [System.Collections.Generic.List[string]]::new($files)
$orderedFiles.Sort([StringComparer]::Ordinal)
$outputDirectory = [System.IO.Path]::GetDirectoryName($outputFullPath)
[void][System.IO.Directory]::CreateDirectory($outputDirectory)
$tempPath = [System.IO.Path]::Combine($outputDirectory, [System.IO.Path]::GetRandomFileName())
$encoding = [System.Text.UTF8Encoding]::new($false)

try {
    $writer = [System.IO.StreamWriter]::new($tempPath, $false, $encoding)
    try {
        $writer.WriteLine('===== REPOSITORY CONTEXT =====')
        $writer.WriteLine("Included files: $($orderedFiles.Count)")
        $writer.WriteLine("Discovered projects: $($knownProjects.Count)")
        $writer.WriteLine("External project directories: $($externalProjectDirectories.Count)")
        $writer.WriteLine('Dependencies, generated output, and lockfiles are excluded by name.')
        $writer.WriteLine('External paths may start with ../ or be absolute on another volume.')
        $writer.WriteLine()
        $writer.WriteLine('===== FILE INDEX =====')
        foreach ($file in $orderedFiles) {
            $relative = [System.IO.Path]::GetRelativePath($repoRoot, $file).Replace('\', '/')
            $writer.WriteLine($relative)
        }
        $writer.WriteLine('===== END FILE INDEX =====')
        $writer.WriteLine()

        foreach ($file in $orderedFiles) {
            $relative = [System.IO.Path]::GetRelativePath($repoRoot, $file).Replace('\', '/')
            $writer.WriteLine("===== BEGIN FILE: $relative =====")
            $writer.WriteLine([System.IO.File]::ReadAllText($file))
            $writer.WriteLine("===== END FILE: $relative =====")
            $writer.WriteLine()
        }
    } finally {
        $writer.Dispose()
    }
    [System.IO.File]::Move($tempPath, $outputFullPath, $true)
} finally {
    if ([System.IO.File]::Exists($tempPath)) { [System.IO.File]::Delete($tempPath) }
}

Write-Output ("Wrote {0} files from {1} projects ({2} external directories) to {3}" -f
    $files.Count, $knownProjects.Count, $externalProjectDirectories.Count, $outputFullPath)
