[CmdletBinding()]
param([string]$ArchivePath, [switch]$KeepInstalledForUi)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-RelativeFilePath([string]$BaseDirectory, [string]$FullPath) {
    $prefix = $BaseDirectory.TrimEnd('\') + '\'
    if (-not $FullPath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Chemin hors du dossier de base : $FullPath"
    }
    return $FullPath.Substring($prefix.Length)
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$testId = [Guid]::NewGuid().ToString('N')
$testRoot = Join-Path $repoRoot ("artifacts\validation\installer\iso é-$($testId.Substring(0, 8))")
[void][IO.Directory]::CreateDirectory($testRoot)
$buildParameters = @{ TestRoot = $testRoot; TestId = $testId }
if ($ArchivePath) { $buildParameters.ArchivePath = $ArchivePath }
$build = & (Join-Path $PSScriptRoot 'Build-Installer.ps1') @buildParameters
$installPath = Join-Path $testRoot 'Programs\Temhalo'
$registryPath = 'HKCU:\' + $build.UninstallRegistrySubKey
$legacyRegistryPath = 'HKCU:\' + $build.LegacyNsisRegistrySubKey
$profileData = Join-Path $testRoot 'profile data'
[void][IO.Directory]::CreateDirectory($profileData)
$profileSentinel = Join-Path $profileData 'preserve-settings-and-recordings.bin'
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$sentinelBytes = New-Object byte[] 128
try { $rng.GetBytes($sentinelBytes) } finally { $rng.Dispose() }
[IO.File]::WriteAllBytes($profileSentinel, $sentinelBytes)
$sentinelHash = (Get-FileHash -LiteralPath $profileSentinel).Hash
$checks = [Collections.Generic.List[object]]::new()
$reportPath = Join-Path $testRoot 'installer-test.json'
$streamDeckIni = Join-Path $testRoot 'streamdeck-test.ini'
# Windows INI APIs preserve UTF-16 when the file already has its BOM.
[IO.File]::WriteAllText($streamDeckIni, '', [Text.UnicodeEncoding]::new($false, $true))
$installedFiles = @(Get-ChildItem -LiteralPath (Join-Path $build.BuildDirectory 'payload\Temhalo') -Recurse -File)

function Assert-Check([bool]$Condition, [string]$Name) {
    if (-not $Condition) { throw "Échec : $Name" }
    $checks.Add([PSCustomObject]@{ Name = $Name; Passed = $true })
    Write-Host "OK : $Name"
}
function Invoke-TestExecutable([string]$Executable, [string]$Arguments, [int]$ExpectedExit = 0, [switch]$ExpectNonZero) {
    $process = Start-Process -FilePath $Executable -ArgumentList $Arguments -WindowStyle Hidden -PassThru
    if (-not $process.WaitForExit(90000)) { throw "Processus non terminé après 90 secondes : $Executable" }
    if ($ExpectNonZero) {
        if ($process.ExitCode -eq 0) { throw "Code 0 inattendu (échec attendu) : $Executable" }
    }
    elseif ($process.ExitCode -ne $ExpectedExit) {
        throw "Code $($process.ExitCode), attendu $ExpectedExit : $Executable"
    }
}
function Invoke-Setup([switch]$ExpectNonZero) {
    Invoke-TestExecutable $build.Installer "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR=`"$installPath`"" -ExpectNonZero:$ExpectNonZero
}
function Invoke-StreamDeckSetup([string]$Options) {
    Invoke-TestExecutable $build.Installer "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART $Options /DIR=`"$installPath`""
}
function Read-StreamDeckTestValue([string]$Name) {
    $match = @(Get-Content -LiteralPath $streamDeckIni | Select-String -Pattern ('^' + [regex]::Escape($Name) + '=(.*)$'))
    if ($match.Count -ne 1) { throw "Valeur de test Stream Deck absente ou ambiguë : $Name" }
    return $match[0].Matches[0].Groups[1].Value
}
function Invoke-Uninstall([switch]$ExpectRefused) {
    $uninstaller = Join-Path $installPath 'unins000.exe'
    $process = Start-Process -FilePath $uninstaller -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -WindowStyle Hidden -PassThru
    if (-not $process.WaitForExit(90000)) { throw "Processus de désinstallation non terminé après 90 secondes : $uninstaller" }
    # Inno Setup's unins000.exe copies itself to %TEMP% and spawns the second-phase child;
    # wait until all second-phase uninstall processes have completed before asserting state.
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    while ([DateTime]::UtcNow -lt $deadline) {
        $phase2 = @(Get-CimInstance Win32_Process -Filter "CommandLine LIKE '%/SECONDPHASE%'" -ErrorAction SilentlyContinue |
            Where-Object { $_.CommandLine -like "*$testId*" -or $_.CommandLine -like "*$installPath*" })
        if ($phase2.Count -eq 0) {
            if ($ExpectRefused -or (-not (Test-Path -LiteralPath $registryPath))) { break }
        }
        Start-Sleep -Milliseconds 250
    }
    if ($ExpectRefused) {
        if (-not (Test-Path -LiteralPath $registryPath)) { throw "Désinstallation réussie alors qu'un refus était attendu." }
    }
    elseif ($process.ExitCode -ne 0) {
        throw "Code de désinstallation inattendu : $($process.ExitCode)"
    }
}
function Assert-Payload {
    foreach ($file in $installedFiles) {
        $relative = Get-RelativeFilePath (Join-Path $build.BuildDirectory 'payload\Temhalo') $file.FullName
        $installed = Join-Path $installPath $relative
        if (-not (Test-Path -LiteralPath $installed -PathType Leaf) -or (Get-FileHash -LiteralPath $installed).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
            throw "Fichier différent/absent : $relative"
        }
    }
    Assert-Check $true "$($installedFiles.Count) fichiers installés conformes par SHA-256"
}
function Assert-Profile {
    Assert-Check ((Get-FileHash -LiteralPath $profileSentinel).Hash -eq $sentinelHash) 'Données du profil conservées'
}

$status = 'failed'
try {
    Assert-Check (-not (Test-Path -LiteralPath $registryPath)) 'Identité de test absente avant installation'

    # Simulate a legacy NSIS installation to verify seamless migration without duplicate entries.
    [void][IO.Directory]::CreateDirectory($installPath)
    'Legacy NSIS uninstaller fixture.' | Set-Content -LiteralPath (Join-Path $installPath 'Uninstall.exe') -Encoding ASCII
    New-Item -Path $legacyRegistryPath -Force | Out-Null
    Set-ItemProperty -LiteralPath $legacyRegistryPath -Name InstallLocation -Value $installPath
    Set-ItemProperty -LiteralPath $legacyRegistryPath -Name NumericVersion -Value '0.7.0.14'

    Invoke-Setup
    Assert-Payload
    Assert-Check (-not (Test-Path -LiteralPath $legacyRegistryPath)) 'Ancienne clé NSIS retirée lors de la migration vers Inno Setup'
    Assert-Check (-not (Test-Path -LiteralPath (Join-Path $installPath 'Uninstall.exe'))) 'Ancien Uninstall.exe NSIS retiré lors de la migration'

    $registration = Get-ItemProperty -LiteralPath $registryPath
    $registeredLocation = ([string]$registration.InstallLocation).TrimEnd('\')
    Assert-Check ($registeredLocation -eq $installPath -and $registration.DisplayVersion -eq $build.Version) 'Enregistrement HKCU Inno Setup et version corrects'
    Assert-Check ($registration.UninstallString -eq ('"' + $installPath + '\unins000.exe"')) 'Commande de désinstallation citée correctement'
    $shell = New-Object -ComObject WScript.Shell
    foreach ($shortcut in @((Join-Path $testRoot 'Desktop\Temhalo.lnk'), (Join-Path $testRoot 'Start Menu\Temhalo\Temhalo.lnk'))) {
        $link = $shell.CreateShortcut($shortcut)
        Assert-Check ($link.TargetPath -eq (Join-Path $installPath 'Temhalo.App.exe') -and $link.WorkingDirectory -eq $installPath) 'Raccourci cible et dossier de travail corrects'
        Assert-Check ($link.IconLocation -eq ((Join-Path $installPath 'Assets\Brand\temhalo.ico') + ',0')) 'Icône Temhalo du raccourci'
        Assert-Check ($link.Arguments -eq ('--data-directory "' + $profileData + '"')) 'Profil du raccourci isolé du profil personnel'
    }
    Assert-Profile

    # All ShellExecute calls are simulated only in TEST_ROOT builds. Never open
    # Elgato or change the developer's real plugin/profile during automated tests.
    Invoke-StreamDeckSetup '/TESTSD=present'
    Assert-Check ((Read-StreamDeckTestValue 'Available') -eq '1' -and (Read-StreamDeckTestValue 'Selected') -eq '1') 'Plugin proposé par défaut lorsque Stream Deck est détecté'
    Assert-Check ((Read-StreamDeckTestValue 'Status') -eq 'silent') 'Mode silencieux : aucune ouverture de Stream Deck'
    $registeredKey = Get-Item -LiteralPath $registryPath
    try { $pluginChoice = $registeredKey.GetValue('InstallStreamDeckPlugin', $null) }
    finally { $registeredKey.Dispose() }
    Assert-Check ($null -eq $pluginChoice) 'Mode silencieux : choix interactif non créé'
    Invoke-StreamDeckSetup '/TESTSD=present /TESTPLUGINUI=1'
    Assert-Check ((Read-StreamDeckTestValue 'Status') -eq 'opened' -and (Read-StreamDeckTestValue 'Package') -ceq (Join-Path $installPath 'plugins\streamdeck\Temhalo.streamDeckPlugin')) 'Plugin sélectionné : remise du paquet installé à Stream Deck'
    Assert-Check ((Get-ItemPropertyValue -LiteralPath $registryPath -Name InstallStreamDeckPlugin) -eq 1) 'Choix du plugin mémorisé pour les mises à jour'
    Invoke-StreamDeckSetup '/TESTSD=present /TESTPLUGINUI=1 /TESTPLUGINCHOICE=0'
    Assert-Check ((Read-StreamDeckTestValue 'Status') -eq 'not-selected') 'Plugin décoché : aucune remise à Stream Deck'
    Invoke-StreamDeckSetup '/TESTSD=present /TESTPLUGINUI=1'
    Assert-Check ((Read-StreamDeckTestValue 'Selected') -eq '0' -and (Read-StreamDeckTestValue 'Status') -eq 'not-selected') 'Mise à jour : choix décoché conservé'
    Invoke-StreamDeckSetup '/TESTSD=missing /TESTPLUGINUI=1'
    Assert-Check ((Read-StreamDeckTestValue 'Available') -eq '0' -and (Read-StreamDeckTestValue 'Selected') -eq '0' -and (Read-StreamDeckTestValue 'Status') -eq 'unavailable') 'Stream Deck absent : option désactivée, installation Temhalo réussie'
    Invoke-StreamDeckSetup '/TESTSD=failure /TESTPLUGINUI=1 /TESTPLUGINCHOICE=1'
    Assert-Check ((Read-StreamDeckTestValue 'Status') -eq 'failed') 'Échec ouverture du plugin : installation Temhalo conservée et récupération manuelle proposée'
    Assert-Payload
    Assert-Profile

    # The updater's parent is still exiting when the installer starts. Wait for
    # that process before replacement, using an isolated helper, never the live app.
    $waitParent = Start-Process -FilePath (Get-Process -Id $PID).Path -ArgumentList '-NoProfile -Command "Start-Sleep -Seconds 4"' -WindowStyle Hidden -PassThru
    $waitTimer = [Diagnostics.Stopwatch]::StartNew()
    Invoke-TestExecutable $build.Installer "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /WAITPID=$($waitParent.Id) /DIR=`"$installPath`""
    $waitTimer.Stop()
    Assert-Check ($waitParent.HasExited -and $waitTimer.Elapsed.TotalSeconds -ge 3) 'Mise à jour : attente de la fermeture du processus parent'
    Assert-Payload
    Assert-Profile

    $foreignFile = Join-Path $installPath 'document-personnel-conserve.txt'
    'Donnée de test ajoutée par un utilisateur.' | Set-Content -LiteralPath $foreignFile -Encoding UTF8
    $foreignHash = (Get-FileHash -LiteralPath $foreignFile).Hash
    $obsoleteFile = Join-Path $installPath 'obsolete-validation.dll'
    'Known retired payload fixture.' | Set-Content -LiteralPath $obsoleteFile
    $binary = Join-Path $installPath 'Temhalo.App.exe'
    $beforeLockHash = (Get-FileHash -LiteralPath $binary).Hash
    $handle = [IO.File]::Open($binary, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    try {
        Invoke-Setup -ExpectNonZero
        Assert-Check ((Get-FileHash -LiteralPath $binary).Hash -eq $beforeLockHash) 'Mise à jour refusée sans modification lorsque le fichier est utilisé'
        Invoke-Uninstall -ExpectRefused
        Assert-Check (Test-Path -LiteralPath $registryPath) 'Désinstallation refusée et enregistrement conservé lorsque le fichier est utilisé'
    }
    finally { $handle.Dispose() }
    Assert-Payload

    # A same-version update repairs a missing XAML resource without touching data.
    $missingResource = [IO.Path]::GetFullPath((Join-Path $installPath 'MainWindow.xbf'))
    if (-not $missingResource.StartsWith($installPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin de test hors installation.' }
    Remove-Item -LiteralPath $missingResource
    Invoke-Setup
    Assert-Payload
    Assert-Check (-not (Test-Path -LiteralPath $obsoleteFile)) 'Fichier connu devenu obsolète retiré à la mise à jour'
    Assert-Check ((Get-FileHash -LiteralPath $foreignFile).Hash -eq $foreignHash) 'Fichier personnel conservé lors de la réparation'
    Assert-Profile

    # Compare numeric versions using the real installer without a second payload.
    Set-ItemProperty -LiteralPath $registryPath -Name NumericVersion -Value '99.0.0.0'
    Invoke-Setup -ExpectNonZero
    Assert-Payload
    Set-ItemProperty -LiteralPath $registryPath -Name NumericVersion -Value $build.NumericVersion
    Assert-Check $true "Installation d'une version antérieure refusée"

    Invoke-Uninstall
    Assert-Check (-not (Test-Path -LiteralPath $registryPath)) 'Entrée des applications installées retirée'
    Assert-Check (-not (Test-Path -LiteralPath (Join-Path $testRoot 'Desktop\Temhalo.lnk'))) 'Raccourci Bureau retiré'
    Assert-Check (-not (Test-Path -LiteralPath (Join-Path $testRoot 'Start Menu\Temhalo'))) 'Dossier Temhalo du menu Démarrer retiré'
    $remaining = @(Get-ChildItem -LiteralPath $installPath -Recurse -File)
    Assert-Check ($remaining.Count -eq 1 -and $remaining[0].FullName -eq $foreignFile) 'Seul le fichier personnel ajouté reste dans le dossier'
    Assert-Profile
    Assert-Check ((Get-FileHash -LiteralPath $foreignFile).Hash -eq $foreignHash) 'Fichier personnel conservé lors de la désinstallation'
    # Remove only our sentinel, after validating the absolute test boundary.
    if (-not $foreignFile.StartsWith($testRoot + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Chemin de test hors dossier autorisé.' }
    Remove-Item -LiteralPath $foreignFile
    [IO.Directory]::Delete($installPath, $false)
    Invoke-Setup
    Assert-Payload
    Assert-Profile
    if (-not $KeepInstalledForUi) {
        Invoke-Uninstall
        Assert-Check (-not (Test-Path -LiteralPath $installPath)) "Dossier d'installation vide entièrement retiré"
        Assert-Profile
    }
    $status = 'passed'
}
catch { $status = 'failed'; $failure = $_.Exception.Message; throw }
finally {
    if (Test-Path -LiteralPath $legacyRegistryPath) { Remove-Item -LiteralPath $legacyRegistryPath -Recurse -Force -ErrorAction SilentlyContinue }
    [PSCustomObject]@{
        Status = $status; At = [DateTimeOffset]::Now.ToString('o'); Checks = $checks.ToArray()
        Build = $build; InstallDirectory = $installPath; ProfileData = $profileData
        KeptInstalledForUi = [bool]$KeepInstalledForUi; CleanWindowsVmTested = $false
        Failure = if (Get-Variable failure -ErrorAction SilentlyContinue) { $failure } else { $null }
    } | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding UTF8
    Write-Host "Rapport : $reportPath"
}
