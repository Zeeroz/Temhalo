#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string]$ArchivePath)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$archive = (Resolve-Path -LiteralPath $ArchivePath).Path
$expected = ((Get-Content -LiteralPath ($archive + '.sha256') -Raw).Trim() -split '\s+')[0]
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expected) { throw 'SHA-256 du ZIP invalide.' }
$destination = Join-Path $repoRoot ('artifacts\validation\stage6\extracted with spaces-' + [Guid]::NewGuid().ToString('N'))
[IO.Compression.ZipFile]::ExtractToDirectory($archive, $destination)
$package = Join-Path $destination 'Temhalo'
$manifest = Get-Content -LiteralPath (Join-Path $package 'package-manifest.json') -Raw | ConvertFrom-Json
$prefix = [IO.Path]::GetFullPath($package).TrimEnd('\') + '\'
foreach ($entry in $manifest.Files) {
    $path = [IO.Path]::GetFullPath((Join-Path $package $entry.Path))
    if (-not $path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin hors du package.' }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.Sha256 -or (Get-Item -LiteralPath $path).Length -ne $entry.Bytes) { throw "Fichier invalide : $($entry.Path)" }
}
$actualFiles = @(Get-ChildItem -LiteralPath $package -Recurse -File)
if ($actualFiles.Count -ne @($manifest.Files).Count + 1) { throw 'Fichiers supplémentaires non annoncés dans le package.' }
foreach ($file in 'Temhalo.App.exe','coreclr.dll','hostfxr.dll','Microsoft.UI.Xaml.dll','temhalo.portable.json','Licenses\nuget-inventory.json','Assets\Brand\temhalo.ico','Assets\Brand\splash\temhalo-splash-dark.png','Temhalo.App.pri','App.xbf','MainWindow.xbf','Views\DashboardPage.xbf','Styles\Colors.xbf','Styles\Controls.xbf') {
    if (-not (Test-Path -LiteralPath (Join-Path $package $file) -PathType Leaf)) { throw "Fichier essentiel absent : $file" }
}
if (@($actualFiles | Where-Object { $_.Extension -in '.dpapi','.log','.pfx','.p12','.cs' -or $_.Name -eq 'native-tools.resolved.json' }).Count) { throw 'Fichier privé/source inattendu dans le package.' }
$streamDeckPackage = Join-Path $package 'plugins/streamdeck/Temhalo.streamDeckPlugin'
if (-not (Test-Path -LiteralPath $streamDeckPackage -PathType Leaf)) { throw 'Plugin Stream Deck absent du package.' }
$streamDeckDigest = ((Get-Content -LiteralPath ($streamDeckPackage + '.sha256') -Raw).Trim() -split '\s+')[0]
if ((Get-FileHash -LiteralPath $streamDeckPackage).Hash -ne $streamDeckDigest) { throw 'Empreinte du plugin Stream Deck invalide.' }
$streamDeckZip = [IO.Compression.ZipFile]::OpenRead($streamDeckPackage)
try {
    $entry = $streamDeckZip.GetEntry('com.temhalo.streamdeck.sdPlugin/manifest.json')
    if (-not $entry) { throw 'Manifeste Stream Deck absent.' }
    $reader = [IO.StreamReader]::new($entry.Open())
    try { $streamDeckManifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    $requiredActions = @('relay','protection','direct','preset','increase','decrease','delay','status','dial' |
        ForEach-Object { 'com.temhalo.streamdeck.' + $_ })
    $actualActions = @($streamDeckManifest.Actions | ForEach-Object UUID)
    if ($streamDeckManifest.UUID -cne 'com.temhalo.streamdeck' -or $actualActions.Count -ne $requiredActions.Count -or
        @(Compare-Object $requiredActions $actualActions -CaseSensitive).Count -ne 0) { throw 'Actions du plugin Stream Deck absentes, dupliquées ou inattendues.' }
    if (@($streamDeckZip.Entries | Where-Object { $_.FullName -match '(?i)(^|/)(logs|node_modules)/|\.dpapi$' }).Count) { throw 'Fichiers privés ou de développement dans le plugin.' }
}
finally { $streamDeckZip.Dispose() }
$icon = [IO.File]::ReadAllBytes((Join-Path $package 'Assets\Brand\temhalo.ico'))
if ([BitConverter]::ToUInt16($icon, 2) -ne 1) { throw 'ICO invalide.' }
$sizes = @(); for ($i = 0; $i -lt [BitConverter]::ToUInt16($icon, 4); $i++) { $width = [int]$icon[6 + 16 * $i]; if ($width -eq 0) { $width = 256 }; $sizes += $width }
foreach ($size in 16,32,48,256) { if ($sizes -notcontains $size) { throw "Taille ICO absente : $size" } }
$runtime = Get-Content -LiteralPath (Join-Path $package 'Temhalo.App.runtimeconfig.json') -Raw | ConvertFrom-Json
if (@($runtime.runtimeOptions.includedFrameworks).Count -ne 1 -or $runtime.runtimeOptions.includedFrameworks[0].name -cne 'Microsoft.NETCore.App') { throw 'Runtime autonome .NET incomplet ou inattendu.' }
$report = [PSCustomObject]@{ Status = 'passed'; Archive = $archive; ExtractedDirectory = $package; FilesVerified = @($manifest.Files).Count; IconSizes = $sizes; Runtime = $runtime.runtimeOptions.includedFrameworks; GuiStarted = $false }
$report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $destination 'package-test.json') -Encoding UTF8
Write-Output $report
