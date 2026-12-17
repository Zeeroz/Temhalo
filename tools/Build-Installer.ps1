[CmdletBinding()]
param(
    [string]$ArchivePath,
    [string]$OutputPath,
    [ValidatePattern('^\d+\.\d+\.\d+\.\d+$')][string]$NumericVersion,
    [string]$TestRoot,
    [ValidatePattern('^[a-f0-9]{32}$')][string]$TestId
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-RelativeFilePath([string]$BaseDirectory, [string]$FullPath) {
    $prefix = $BaseDirectory.TrimEnd('\') + '\'
    if (-not $FullPath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Chemin hors du dossier de base : $FullPath"
    }
    return $FullPath.Substring($prefix.Length)
}

function Find-InnoSetupCompiler {
    $candidates = [Collections.Generic.List[string]]::new()
    foreach ($dir in @(
        "${env:ProgramFiles(x86)}\Inno Setup 6",
        "$env:ProgramFiles\Inno Setup 6",
        "$env:LOCALAPPDATA\Programs\Inno Setup 6",
        "$env:ProgramFiles\Inno Setup 7",
        "${env:ProgramFiles(x86)}\Inno Setup 7",
        "$env:LOCALAPPDATA\Programs\Inno Setup 7"
    )) {
        if ($dir) { $candidates.Add((Join-Path $dir 'ISCC.exe')) }
    }
    foreach ($regPath in @(
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 6_is1',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 7_is1',
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup 7_is1'
    )) {
        if (-not (Test-Path -LiteralPath $regPath)) { continue }
        $item = Get-ItemProperty -LiteralPath $regPath -Name InstallLocation -ErrorAction SilentlyContinue
        if ($item -and $item.PSObject.Properties['InstallLocation'] -and $item.InstallLocation) {
            $candidates.Add((Join-Path ([string]$item.InstallLocation) 'ISCC.exe'))
        }
    }
    $cmd = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if ($cmd -and $cmd.Source) { $candidates.Add($cmd.Source) }

    foreach ($candidate in $candidates) {
        if (-not $candidate -or -not (Test-Path -LiteralPath $candidate -PathType Leaf)) { continue }
        # Skip package-manager shims (e.g. Chocolatey bin\ISCC.exe) that do not sit in the Inno Setup install directory.
        $dir = [IO.Path]::GetDirectoryName($candidate)
        if (Test-Path -LiteralPath (Join-Path $dir 'license.txt') -PathType Leaf) {
            return $candidate
        }
    }
    throw 'Inno Setup 6.7+ introuvable (installez-le via : winget install JRSoftware.InnoSetup ou choco upgrade innosetup).'
}

function Get-InnoSetupVersion([string]$InnoDirectory) {
    $whatsNew = Join-Path $InnoDirectory 'whatsnew.htm'
    if (Test-Path -LiteralPath $whatsNew -PathType Leaf) {
        $match = [regex]::Match((Get-Content -LiteralPath $whatsNew -Raw), '<a\s+name="(\d+\.\d+\.\d+)"')
        if ($match.Success) { return [version]$match.Groups[1].Value }
    }
    return $null
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
[xml]$properties = Get-Content -LiteralPath (Join-Path $repoRoot 'Directory.Build.props') -Raw
$version = [string]$properties.Project.PropertyGroup.Version
if ($version -notmatch '^(\d+)\.(\d+)\.(\d+)(?:-preview\.(\d+))?$') { throw 'Version non prise en charge : fournir une version stable ou -preview.N.' }
if (-not $NumericVersion) {
    $revision = if ($Matches.ContainsKey(4)) { $Matches[4] } else { '65535' }
    $NumericVersion = "$($Matches[1]).$($Matches[2]).$($Matches[3]).$revision"
}
if (@($NumericVersion.Split('.') | Where-Object { [int]$_ -gt 65535 }).Count) { throw 'Composante de version supérieure à 65535.' }
if ([bool]$TestRoot -ne [bool]$TestId) { throw 'TestRoot et TestId doivent être fournis ensemble.' }
if ($TestRoot) {
    $TestRoot = [IO.Path]::GetFullPath($TestRoot)
    $testPrefix = Join-Path $repoRoot 'artifacts\validation\installer\'
    if (-not $TestRoot.StartsWith($testPrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Le mode de test doit rester sous artifacts\validation\installer.' }
}
if (-not $ArchivePath) { $ArchivePath = Join-Path $repoRoot "artifacts\packages\Temhalo-$version-win-x64.zip" }
$archive = (Resolve-Path -LiteralPath $ArchivePath).Path
$expectedHash = ((Get-Content -LiteralPath ($archive + '.sha256') -Raw).Trim() -split '\s+')[0]
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expectedHash) { throw 'Empreinte du package source invalide.' }

$compiler = Find-InnoSetupCompiler
$innoDirectory = [IO.Path]::GetDirectoryName($compiler)
$innoVersion = Get-InnoSetupVersion $innoDirectory
if (-not $innoVersion -or $innoVersion -lt [version]'6.7.0') {
    throw "Inno Setup 6.7.0 ou ultérieur requis (style Windows 11 clair/sombre). Version détectée : $innoVersion ($compiler)."
}
$innoLicense = Join-Path $innoDirectory 'license.txt'
if (-not (Test-Path -LiteralPath $innoLicense -PathType Leaf)) { throw "Licence Inno Setup introuvable : $innoLicense" }

$buildDirectory = Join-Path $repoRoot ('artifacts\installer\build-' + [Guid]::NewGuid().ToString('N'))
$payload = Join-Path $buildDirectory 'payload\Temhalo'
$generated = Join-Path $buildDirectory 'generated'
[void][IO.Directory]::CreateDirectory($generated)
if (-not $OutputPath) {
    $OutputPath = if ($TestRoot) { Join-Path $TestRoot 'Temhalo-Test-Setup.exe' } else { Join-Path $repoRoot "artifacts\packages\Temhalo-$version-Setup-x64.exe" }
}
$OutputPath = [IO.Path]::GetFullPath($OutputPath)
if (Test-Path -LiteralPath $OutputPath) { throw "Installeur déjà présent : $OutputPath. Choisir un nouveau nom pour conserver la livraison précédente." }
$outputDir = [IO.Path]::GetDirectoryName($OutputPath)
$outputBaseName = [IO.Path]::GetFileNameWithoutExtension($OutputPath)
[void][IO.Directory]::CreateDirectory($outputDir)

# Validate every payload byte and every relative path before generating Inno Setup includes.
$zip = [IO.Compression.ZipFile]::OpenRead($archive)
try {
    foreach ($entry in $zip.Entries) {
        $destination = [IO.Path]::GetFullPath((Join-Path (Join-Path $buildDirectory 'payload') $entry.FullName))
        if (-not $destination.StartsWith($payload + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin ZIP hors du dossier Temhalo.' }
    }
}
finally { $zip.Dispose() }
[IO.Compression.ZipFile]::ExtractToDirectory($archive, (Join-Path $buildDirectory 'payload'))
$manifest = Get-Content -LiteralPath (Join-Path $payload 'package-manifest.json') -Raw | ConvertFrom-Json
if ($manifest.Version -ne $version) { throw 'La version du ZIP ne correspond pas au projet.' }
foreach ($entry in $manifest.Files) {
    $path = Join-Path $payload $entry.Path
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.Sha256 -or (Get-Item -LiteralPath $path).Length -ne $entry.Bytes) { throw "Fichier source non conforme : $($entry.Path)" }
}
if (@(Get-ChildItem -LiteralPath $payload -Recurse -File).Count -ne @($manifest.Files).Count + 1) { throw 'Fichiers supplémentaires dans le ZIP source.' }

Copy-Item -LiteralPath (Join-Path $repoRoot 'docs\INSTALLATION-WINDOWS.md') -Destination $payload
Copy-Item -LiteralPath $innoLicense -Destination (Join-Path $payload 'Licenses\InnoSetup-LICENSE.txt')
Copy-Item -LiteralPath (Join-Path $repoRoot 'packaging\windows\INSTALLER-NOTICES.txt') -Destination $payload

$files = @(Get-ChildItem -LiteralPath $payload -Recurse -File | Sort-Object FullName)
$currentPaths = @($files | ForEach-Object { (Get-RelativeFilePath $payload $_.FullName).Replace('\', '/') })
$historyPath = Join-Path $repoRoot 'packaging\windows\uninstall-inventory.json'
$history = if (Test-Path -LiteralPath $historyPath) { @(Get-Content -LiteralPath $historyPath -Raw | ConvertFrom-Json) } else { @() }
if ($TestRoot) { $history += 'obsolete-validation.dll' }
$pathSet = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($item in @($history) + $currentPaths) { [void]$pathSet.Add([string]$item) }
$allPaths = [string[]]::new($pathSet.Count)
$pathSet.CopyTo($allPaths)
[Array]::Sort($allPaths, [StringComparer]::OrdinalIgnoreCase)
foreach ($relative in $allPaths) {
    if ([IO.Path]::IsPathRooted($relative) -or $relative -match '(^|/)\.\.?(/|$)|[\\:*?"<>|$\r\n\{\}]' -or $relative -eq 'Uninstall.exe' -or $relative -eq 'unins000.exe') {
        throw "Chemin d'inventaire non sûr : $relative"
    }
}
# Keep the union across releases: upgrades remove known retired files without touching user additions.
if (-not $TestRoot) {
    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    $jsonLines = @($allPaths | ForEach-Object { '  ' + (ConvertTo-Json -InputObject $_) })
    $jsonContent = "[`r`n" + ($jsonLines -join ",`r`n") + "`r`n]`r`n"
    [IO.File]::WriteAllText($historyPath, $jsonContent, $utf8NoBom)
}

function Escape-IssValue([string]$Value) { return $Value.Replace('"', '""') }
function Escape-PascalString([string]$Value) { return $Value.Replace("'", "''") }
function Write-Utf8Bom([string]$Path, [string[]]$Lines) {
    # Inno Setup expects UTF-8 with BOM for non-ASCII .iss includes.
    [IO.File]::WriteAllLines($Path, $Lines, [Text.UTF8Encoding]::new($true))
}

$directories = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($relative in $allPaths) {
    $parent = [IO.Path]::GetDirectoryName($relative.Replace('/', '\'))
    while ($parent) { [void]$directories.Add($parent); $parent = [IO.Path]::GetDirectoryName($parent) }
}
$directoryPaths = @($directories | Sort-Object { $_.Length } -Descending)

$fileLines = [Collections.Generic.List[string]]::new()
foreach ($file in $files) {
    $relative = Get-RelativeFilePath $payload $file.FullName
    $parent = [IO.Path]::GetDirectoryName($relative)
    $destDir = if ($parent) { '{app}\' + $parent } else { '{app}' }
    $fileLines.Add(('Source: "{0}"; DestDir: "{1}"; Components: app; Flags: ignoreversion' -f (Escape-IssValue $file.FullName), (Escape-IssValue $destDir)))
}
Write-Utf8Bom (Join-Path $generated 'files.iss') $fileLines.ToArray()

$obsolete = @($allPaths | Where-Object { $currentPaths -notcontains $_ })
$obsoleteLines = [Collections.Generic.List[string]]::new()
$obsoleteLines.Add('; Known obsolete files only.')
foreach ($relative in $obsolete) {
    $obsoleteLines.Add(('Type: files; Name: "{{app}}\{0}"' -f (Escape-IssValue $relative.Replace('/', '\'))))
}
Write-Utf8Bom (Join-Path $generated 'obsolete.iss') $obsoleteLines.ToArray()

# Split preflight probes into compact Pascal functions to stay well under bytecode limits.
$probeLines = [Collections.Generic.List[string]]::new()
$probeCalls = [Collections.Generic.List[string]]::new()
$batchIndex = 0
$chunkSize = 80
for ($i = 0; $i -lt $directoryPaths.Count; $i += $chunkSize) {
    $fn = "PreflightDirs$batchIndex"
    $probeCalls.Add($fn)
    $probeLines.Add("function $fn(const TargetDir: String; const Silent: Boolean; var ErrorMsg: String): Boolean;")
    $probeLines.Add('begin')
    $probeLines.Add('  Result := False;')
    $end = [Math]::Min($i + $chunkSize - 1, $directoryPaths.Count - 1)
    for ($j = $i; $j -le $end; $j++) {
        $escaped = Escape-PascalString $directoryPaths[$j]
        $probeLines.Add("  if not CheckNoJunctionsInPath(TargetDir + '\$escaped', Silent, ErrorMsg) then Exit;")
    }
    $probeLines.Add('  Result := True;')
    $probeLines.Add('end;')
    $batchIndex++
}
$probeFileList = @($allPaths) + @('Uninstall.exe')
for ($i = 0; $i -lt $probeFileList.Count; $i += $chunkSize) {
    $fn = "PreflightFiles$batchIndex"
    $probeCalls.Add($fn)
    $probeLines.Add("function $fn(const TargetDir: String; const Silent: Boolean; var ErrorMsg: String): Boolean;")
    $probeLines.Add('begin')
    $probeLines.Add('  Result := False;')
    $end = [Math]::Min($i + $chunkSize - 1, $probeFileList.Count - 1)
    for ($j = $i; $j -le $end; $j++) {
        $escaped = Escape-PascalString ($probeFileList[$j].Replace('/', '\'))
        $probeLines.Add("  if not ProbeOwnedFile(TargetDir + '\$escaped', Silent, ErrorMsg) then Exit;")
    }
    $probeLines.Add('  Result := True;')
    $probeLines.Add('end;')
    $batchIndex++
}
$probeLines.Add('function PreflightOwnedPayload(const TargetDir: String; const Silent: Boolean; var ErrorMsg: String): Boolean;')
$probeLines.Add('begin')
$probeLines.Add('  Result := False;')
foreach ($fn in $probeCalls) {
    $probeLines.Add("  if not $fn(TargetDir, Silent, ErrorMsg) then Exit;")
}
$probeLines.Add('  Result := True;')
$probeLines.Add('end;')
Write-Utf8Bom (Join-Path $generated 'probe.iss') $probeLines.ToArray()

$artworkDir = Join-Path $buildDirectory 'artwork'
& (Join-Path $PSScriptRoot 'New-InstallerArtwork.ps1') -OutputDirectory $artworkDir

$maxRelativePath = ($allPaths | Measure-Object -Property Length -Maximum).Maximum
$scriptPath = Join-Path $repoRoot 'packaging\windows\Temhalo.iss'
$installerSourceHash = (Get-FileHash -LiteralPath $scriptPath -Algorithm SHA256).Hash.ToLowerInvariant()

$arguments = @(
    '/Qp',
    "/DAppVersion=$version",
    "/DAppNumericVersion=$NumericVersion",
    "/DOutputDirPath=$outputDir",
    "/DOutputBaseName=$outputBaseName",
    "/DPayloadDir=$payload",
    "/DGeneratedDir=$generated",
    "/DBrandIconPath=$(Join-Path $repoRoot 'assets\brand\temhalo.ico')",
    "/DArtworkDir=$artworkDir",
    "/DMaxRelativePath=$maxRelativePath"
)
if ($TestRoot) {
    $arguments += "/DTestRoot=$TestRoot"
    $arguments += "/DTestId=$TestId"
}
$arguments += $scriptPath

& $compiler @arguments | Out-Host
if ($LASTEXITCODE -ne 0) { throw "Compilation Inno Setup échouée ($LASTEXITCODE)." }
if (-not (Test-Path -LiteralPath $OutputPath -PathType Leaf)) { throw "Installeur attendu absent après compilation : $OutputPath" }

$sha256 = (Get-FileHash -LiteralPath $OutputPath -Algorithm SHA256).Hash.ToLowerInvariant()
"$sha256  $([IO.Path]::GetFileName($OutputPath))" | Set-Content -LiteralPath ($OutputPath + '.sha256') -Encoding ASCII
$report = [PSCustomObject]@{
    Installer = $OutputPath; Version = $version; NumericVersion = $NumericVersion
    Bytes = (Get-Item -LiteralPath $OutputPath).Length; SHA256 = $sha256
    Compiler = "Inno Setup $innoVersion"; CompilerPath = $compiler
    SourceArchive = $archive; SourceArchiveSHA256 = $expectedHash.ToLowerInvariant()
    PayloadFiles = $currentPaths.Count; HistoricalFiles = $allPaths.Count
    ObsoleteFiles = $obsolete.Count; TestRoot = $TestRoot; TestId = $TestId
    UninstallRegistrySubKey = if ($TestRoot) { "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo.Installer.Test.${TestId}_is1" } else { 'Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo_is1' }
    LegacyNsisRegistrySubKey = if ($TestRoot) { "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo.Installer.Test.$TestId" } else { 'Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo' }
    BuildDirectory = $buildDirectory; Signed = $false
    InstallerSourceSHA256 = $installerSourceHash
}
$report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath ($OutputPath + '.build.json') -Encoding UTF8
Write-Output $report
