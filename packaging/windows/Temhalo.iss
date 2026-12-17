; Installateur de Temhalo (Inno Setup 6.7 — style Windows 11 clair/sombre automatique, aligné sur Twinlane).
; Compilé uniquement via tools/Build-Installer.ps1, qui valide le ZIP autonome et génère les inventaires.

#ifndef AppVersion
  #error AppVersion doit être fourni par Build-Installer.ps1
#endif
#ifndef AppNumericVersion
  #error AppNumericVersion doit être fourni par Build-Installer.ps1
#endif
#ifndef OutputDirPath
  #error OutputDirPath doit être fourni par Build-Installer.ps1
#endif
#ifndef OutputBaseName
  #error OutputBaseName doit être fourni par Build-Installer.ps1
#endif
#ifndef PayloadDir
  #error PayloadDir doit être fourni par Build-Installer.ps1
#endif
#ifndef GeneratedDir
  #error GeneratedDir doit être fourni par Build-Installer.ps1
#endif
#ifndef BrandIconPath
  #error BrandIconPath doit être fourni par Build-Installer.ps1
#endif
#ifndef ArtworkDir
  #error ArtworkDir doit être fourni par Build-Installer.ps1
#endif
#ifndef MaxRelativePath
  #define MaxRelativePath "160"
#endif

#ifdef TestRoot
  #define APP_ID "Temhalo.Installer.Test." + TestId
  #define SETUP_MUTEX "Local\Temhalo.Setup.Test." + TestId
  #define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo.Installer.Test." + TestId + "_is1"
  #define LEGACY_NSIS_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo.Installer.Test." + TestId
#else
  #define APP_ID "Temhalo"
  #define SETUP_MUTEX "Local\Temhalo.Setup"
  #define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo_is1"
  #define LEGACY_NSIS_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo"
#endif

[Setup]
AppId={#APP_ID}
AppName=Temhalo
AppVersion={#AppVersion}
AppVerName=Temhalo {#AppVersion}
AppPublisher=Temhalo
AppPublisherURL=https://github.com/Zeeroz/Temhalo
AppSupportURL=https://github.com/Zeeroz/Temhalo/issues
AppUpdatesURL=https://github.com/Zeeroz/Temhalo/releases
VersionInfoVersion={#AppNumericVersion}
VersionInfoProductVersion={#AppNumericVersion}
VersionInfoProductTextVersion={#AppVersion}
VersionInfoProductName=Temhalo
VersionInfoDescription=Installation de Temhalo pour Windows x64
DefaultDirName={code:GetDefaultDir}
UsePreviousAppDir=yes
UsePreviousSetupType=no
UsePreviousTasks=no
DisableWelcomePage=no
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir={#OutputDirPath}
OutputBaseFilename={#OutputBaseName}
SetupIconFile={#BrandIconPath}
UninstallDisplayIcon={app}\Assets\Brand\temhalo.ico
UninstallDisplayName=Temhalo
UninstallFilesDir={app}
SetupMutex={#SETUP_MUTEX}
WizardStyle=modern dynamic windows11 hidebevels
WizardBackColor=#F3F3F3
WizardBackColorDynamicDark=#202020
WizardImageFile={#ArtworkDir}\welcome-light.png
WizardImageFileDynamicDark={#ArtworkDir}\welcome-dark.png
WizardImageStretch=yes
WizardSmallImageFile={#ArtworkDir}\header-light.png
WizardSmallImageFileDynamicDark={#ArtworkDir}\header-dark.png
WizardResizable=no
Compression=lzma2/max
SolidCompression=yes
CloseApplications=no
RestartApplications=no
ShowLanguageDialog=auto

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Messages]
fr.SetupWindowTitle=Installation de Temhalo
en.SetupWindowTitle=Temhalo Setup
fr.BeveledLabel=Votre live. Votre tempo.
en.BeveledLabel=Your stream. Your tempo.
fr.WelcomeLabel1=Installez votre tempo.
en.WelcomeLabel1=Set your tempo.
fr.WelcomeLabel2=Temhalo {#AppVersion}%nContrôle du délai de diffusion%n%nL'application sera installée pour votre compte Windows, avec une entrée dans le menu Démarrer.%n%nFermez Temhalo avant une mise à jour, une fois votre diffusion terminée.%n%nVos réglages et vos clés chiffrées seront conservés.
en.WelcomeLabel2=Temhalo {#AppVersion}%nLive stream delay control%n%nTemhalo will be installed for your Windows account, with a Start Menu shortcut.%n%nClose Temhalo before updating, once your stream has ended.%n%nYour settings and encrypted keys are preserved.
fr.WizardSelectComponents=Choisissez les composants
en.WizardSelectComponents=Select components
fr.SelectComponentsDesc=Choisissez les composants de Temhalo que vous souhaitez installer.
en.SelectComponentsDesc=Choose which components of Temhalo you want to install.
fr.SelectComponentsLabel2=Le menu Démarrer est inclus. Choisissez le raccourci Bureau et, si Stream Deck est détecté, l'installation ou la mise à jour du plugin Temhalo.
en.SelectComponentsLabel2=Start Menu shortcut is included. Choose Desktop shortcut and, if Stream Deck is detected, the Temhalo Stream Deck plugin.
fr.FinishedHeadingLabel=Temhalo est prêt.
en.FinishedHeadingLabel=Temhalo is ready.
fr.FinishedLabel=Lancez Temhalo depuis le menu Démarrer ou votre Bureau.%n%nSi vous avez choisi le plugin, son installation s'ouvre dans Stream Deck : terminez les éventuelles confirmations dans cette application.%n%nMediaMTX et FFmpeg seront téléchargés et vérifiés au premier démarrage du relais.
en.FinishedLabel=Launch Temhalo from the Start Menu or Desktop.%n%nIf you selected the plugin, its installation opens in Stream Deck: confirm any prompts inside Stream Deck.%n%nMediaMTX and FFmpeg will be downloaded and verified on the first relay start.
fr.FinishedLabelNoIcons=Temhalo {#AppVersion} est installé.%n%nMediaMTX et FFmpeg seront téléchargés et vérifiés au premier démarrage du relais.
en.FinishedLabelNoIcons=Temhalo {#AppVersion} is installed.%n%nMediaMTX and FFmpeg will be downloaded and verified on the first relay start.
fr.ConfirmUninstall=Voulez-vous désinstaller Temhalo et ses raccourcis ?%n%nLes réglages, clés chiffrées, outils téléchargés, journaux et enregistrements dans %%LOCALAPPDATA%%\Temhalo seront conservés.%n%nTerminez votre diffusion et fermez Temhalo avant de continuer.
en.ConfirmUninstall=Uninstall Temhalo and its shortcuts?%n%nYour settings, encrypted keys, downloaded tools, logs and recordings in %%LOCALAPPDATA%%\Temhalo will be preserved.%n%nEnd your stream and close Temhalo before continuing.
fr.UninstalledAll=Temhalo et ses raccourcis ont été retirés.%n%nVos données restent dans %%LOCALAPPDATA%%\Temhalo. Une réinstallation pourra les réutiliser.
en.UninstalledAll=Temhalo and its shortcuts have been removed.%n%nYour data remains in %%LOCALAPPDATA%%\Temhalo and can be reused on reinstall.

[CustomMessages]
fr.CompApp=Temhalo et menu Démarrer
en.CompApp=Temhalo and Start Menu
fr.CompDesktop=Raccourci sur le Bureau
en.CompDesktop=Desktop shortcut
fr.CompStreamDeck=Plugin Stream Deck (facultatif)
en.CompStreamDeck=Stream Deck plugin (optional)
fr.CompStreamDeckMissing=Plugin Stream Deck (Stream Deck non détecté)
en.CompStreamDeckMissing=Stream Deck plugin (Stream Deck not detected)
fr.LaunchApp=Ouvrir Temhalo
en.LaunchApp=Open Temhalo
fr.NewerVersionInstalled=Une version plus récente de Temhalo est déjà installée. Utilisez son installeur pour la réparer.
en.NewerVersionInstalled=A newer version of Temhalo is already installed. Use its installer to repair it.
fr.TemhaloStillRunning=Temhalo est encore ouvert. Fermez-le après la fin de votre live, puis relancez l'installeur.
en.TemhaloStillRunning=Temhalo is still running. Close it after your stream ends, then restart the installer.
fr.JunctionDetected=Le dossier contient une jonction ou un lien symbolique :%n%1%nChoisissez un dossier local ordinaire.
en.JunctionDetected=The directory contains a junction or symbolic link:%n%1%nChoose a regular local folder.
fr.InvalidInstallDir=Le dossier d'installation doit être un dossier dédié nommé Temhalo.
en.InvalidInstallDir=The installation folder must be a dedicated folder named Temhalo.
fr.PathTooLong=Ce chemin dépasse la limite de fichiers de Windows. Utilisez un chemin plus court avec /DIR=chemin\Temhalo.
en.PathTooLong=This path exceeds Windows path length limits. Use a shorter path with /DIR=path\Temhalo.
fr.FileReplacedByDir=Un fichier attendu est remplacé par un dossier ou un lien :%n%1
en.FileReplacedByDir=An expected file was replaced by a directory or link:%n%1
fr.FileInUse=Un fichier de Temhalo est utilisé ou non modifiable.%n%nTerminez votre diffusion et fermez Temhalo, puis choisissez Réessayer.%n%n%1
en.FileInUse=A Temhalo file is currently in use or locked.%n%nEnd your stream and close Temhalo, then click Retry.%n%n%1
fr.StreamDeckOpenFailed=Temhalo est installé, mais le plugin Stream Deck n'a pas pu s'ouvrir automatiquement.%n%nOuvrez-le depuis Réglages -> Stream Deck dans Temhalo, ou double-cliquez sur :%n%1
en.StreamDeckOpenFailed=Temhalo is installed, but the Stream Deck plugin could not be opened automatically.%n%nOpen it from Settings -> Stream Deck inside Temhalo, or double-click:%n%1

[Types]
Name: "custom"; Description: "Personnalisée"; Flags: iscustom

[Components]
Name: "app"; Description: "{cm:CompApp}"; Types: custom; Flags: fixed
Name: "desktop"; Description: "{cm:CompDesktop}"; Types: custom
Name: "streamdeck"; Description: "{cm:CompStreamDeck}"; Types: custom; Check: IsStreamDeckAvailable
Name: "streamdeck_missing"; Description: "{cm:CompStreamDeckMissing}"; Check: not IsStreamDeckAvailable

[InstallDelete]
; Retire l'ancien désinstalleur NSIS et les fichiers retirés par des versions précédentes.
Type: files; Name: "{app}\Uninstall.exe"
#ifdef TestRoot
Type: files; Name: "{#TestRoot}\Start Menu\Temhalo\Désinstaller Temhalo.lnk"
#else
Type: files; Name: "{autoprograms}\Temhalo\Désinstaller Temhalo.lnk"
#endif
#include GeneratedDir + "\obsolete.iss"

[Files]
#include GeneratedDir + "\files.iss"

[Icons]
#ifdef TestRoot
Name: "{#TestRoot}\Start Menu\Temhalo\Temhalo"; Filename: "{app}\Temhalo.App.exe"; Parameters: "--data-directory ""{#TestRoot}\profile data"""; WorkingDir: "{app}"; IconFilename: "{app}\Assets\Brand\temhalo.ico"; Comment: "Contrôle du délai de diffusion"; Components: app
Name: "{#TestRoot}\Desktop\Temhalo"; Filename: "{app}\Temhalo.App.exe"; Parameters: "--data-directory ""{#TestRoot}\profile data"""; WorkingDir: "{app}"; IconFilename: "{app}\Assets\Brand\temhalo.ico"; Comment: "Contrôle du délai de diffusion"; Components: desktop
#else
Name: "{autoprograms}\Temhalo\Temhalo"; Filename: "{app}\Temhalo.App.exe"; WorkingDir: "{app}"; IconFilename: "{app}\Assets\Brand\temhalo.ico"; Comment: "Contrôle du délai de diffusion"; Components: app
Name: "{autodesktop}\Temhalo"; Filename: "{app}\Temhalo.App.exe"; WorkingDir: "{app}"; IconFilename: "{app}\Assets\Brand\temhalo.ico"; Comment: "Contrôle du délai de diffusion"; Components: desktop
#endif

[UninstallDelete]
#ifdef TestRoot
Type: dirifempty; Name: "{#TestRoot}\Start Menu\Temhalo"
#else
Type: dirifempty; Name: "{autoprograms}\Temhalo"
#endif

[Run]
Filename: "{app}\Temhalo.App.exe"; Description: "{cm:LaunchApp}"; Flags: nowait postinstall skipifsilent

[Code]
const
  TEMHALO_SYNCHRONIZE = $00100000;
  TEMHALO_WAIT_OBJECT_0 = $00000000;
  TEMHALO_INVALID_FILE_ATTRS = $FFFFFFFF;
  TEMHALO_ATTR_DIRECTORY = $00000010;
  TEMHALO_ATTR_REPARSE_POINT = $00000400;
  TEMHALO_GENERIC_WRITE_DELETE = $40010000;
  TEMHALO_OPEN_EXISTING = 3;
  TEMHALO_ATTR_NORMAL = $80;
  TEMHALO_INVALID_HANDLE = $FFFFFFFF;

var
  PreviousInstallDir: String;
  HasPreviousInstall: Boolean;
  StreamDeckAvailable: Boolean;
  #ifdef TestRoot
  TestStreamDeckMode: String;
  TestStreamDeckUi: String;
  TestPluginChoice: String;
  #endif

function OpenProcess(dwDesiredAccess: Cardinal; bInheritHandle: Boolean; dwProcessId: Cardinal): THandle;
  external 'OpenProcess@kernel32.dll stdcall';
function WaitForSingleObject(hHandle: THandle; dwMilliseconds: Cardinal): Cardinal;
  external 'WaitForSingleObject@kernel32.dll stdcall';
function CloseHandle(hObject: THandle): Boolean;
  external 'CloseHandle@kernel32.dll stdcall';
function GetFileAttributesW(lpFileName: String): Cardinal;
  external 'GetFileAttributesW@kernel32.dll stdcall';
function CreateFileW(lpFileName: String; dwDesiredAccess, dwShareMode: Cardinal; lpSecurityAttributes: LongWord; dwCreationDisposition, dwFlagsAndAttributes: Cardinal; hTemplateFile: THandle): THandle;
  external 'CreateFileW@kernel32.dll stdcall';

function ReadRegisteredString(const ValueName: String; var ResultStr: String): Boolean;
begin
  Result := RegQueryStringValue(HKCU, '{#UNINSTALL_KEY}', ValueName, ResultStr);
  if not Result then
    Result := RegQueryStringValue(HKCU, '{#LEGACY_NSIS_KEY}', ValueName, ResultStr);
end;

function ReadRegisteredDWord(const ValueName: String; var ResultVal: Cardinal): Boolean;
begin
  Result := RegQueryDWordValue(HKCU, '{#UNINSTALL_KEY}', ValueName, ResultVal);
  if not Result then
    Result := RegQueryDWordValue(HKCU, '{#LEGACY_NSIS_KEY}', ValueName, ResultVal);
end;

function GetDefaultDir(Param: String): String;
begin
  if PreviousInstallDir <> '' then
    Result := RemoveBackslashUnlessRoot(PreviousInstallDir)
  else
    Result := ExpandConstant('{localappdata}\Programs\Temhalo');
end;

function DetectStreamDeck(): Boolean;
var
  ProgId, OpenCmd: String;
begin
  Result := False;
  #ifdef TestRoot
    TestStreamDeckMode := ExpandConstant('{param:TESTSD|}');
    TestStreamDeckUi := ExpandConstant('{param:TESTPLUGINUI|}');
    TestPluginChoice := ExpandConstant('{param:TESTPLUGINCHOICE|}');
    if (TestStreamDeckMode = 'present') or (TestStreamDeckMode = 'failure') then
      Result := True;
  #else
    if RegQueryStringValue(HKCR, '.streamDeckPlugin', '', ProgId) and (ProgId <> '') then
    begin
      if RegQueryStringValue(HKCR, ProgId + '\shell\open\command', '', OpenCmd) and (OpenCmd <> '') then
        Result := True;
    end;
  #endif
end;

function IsStreamDeckAvailable(): Boolean;
begin
  Result := StreamDeckAvailable;
end;

function CheckNoJunctionsInPath(const PathToCheck: String; const Silent: Boolean; var ErrorMsg: String): Boolean;
var
  Current, Parent: String;
  Attrs: Cardinal;
begin
  Result := True;
  Current := RemoveBackslashUnlessRoot(PathToCheck);
  while Current <> '' do
  begin
    Attrs := GetFileAttributesW(Current);
    if (Attrs <> TEMHALO_INVALID_FILE_ATTRS) and ((Attrs and TEMHALO_ATTR_REPARSE_POINT) <> 0) then
    begin
      ErrorMsg := FmtMessage(CustomMessage('JunctionDetected'), [Current]);
      if not Silent then
        MsgBox(ErrorMsg, mbCriticalError, MB_OK);
      Result := False;
      Exit;
    end;
    Parent := ExtractFileDir(Current);
    if (Parent = Current) or (Parent = '') then
      Break;
    Current := Parent;
  end;
end;

function ValidateInstallDirectory(const TargetDir: String; const Silent: Boolean; var ErrorMsg: String): Boolean;
var
  CleanDir: String;
begin
  CleanDir := RemoveBackslashUnlessRoot(TargetDir);
  if CompareText(ExtractFileName(CleanDir), 'Temhalo') <> 0 then
  begin
    ErrorMsg := CustomMessage('InvalidInstallDir');
    if not Silent then
      MsgBox(ErrorMsg, mbCriticalError, MB_OK);
    Result := False;
    Exit;
  end;
  if Length(CleanDir) + {#MaxRelativePath} + 1 >= 260 then
  begin
    ErrorMsg := CustomMessage('PathTooLong');
    if not Silent then
      MsgBox(ErrorMsg, mbCriticalError, MB_OK);
    Result := False;
    Exit;
  end;
  Result := CheckNoJunctionsInPath(CleanDir, Silent, ErrorMsg);
end;

function ProbeOwnedFile(const FilePath: String; const Silent: Boolean; var ErrorMsg: String): Boolean;
var
  Attrs: Cardinal;
  Handle: THandle;
begin
  Result := True;
  Attrs := GetFileAttributesW(FilePath);
  if Attrs = TEMHALO_INVALID_FILE_ATTRS then
    Exit;
  if (Attrs and (TEMHALO_ATTR_DIRECTORY or TEMHALO_ATTR_REPARSE_POINT)) <> 0 then
  begin
    ErrorMsg := FmtMessage(CustomMessage('FileReplacedByDir'), [FilePath]);
    if not Silent then
      MsgBox(ErrorMsg, mbCriticalError, MB_OK);
    Result := False;
    Exit;
  end;
  while True do
  begin
    Handle := CreateFileW(FilePath, TEMHALO_GENERIC_WRITE_DELETE, 0, 0, TEMHALO_OPEN_EXISTING, TEMHALO_ATTR_NORMAL, 0);
    if Handle <> TEMHALO_INVALID_HANDLE then
    begin
      CloseHandle(Handle);
      Exit;
    end;
    ErrorMsg := FmtMessage(CustomMessage('FileInUse'), [FilePath]);
    if Silent then
    begin
      Result := False;
      Exit;
    end;
    if MsgBox(ErrorMsg, mbError, MB_RETRYCANCEL) <> IDRETRY then
    begin
      Result := False;
      Exit;
    end;
  end;
end;

#include GeneratedDir + "\probe.iss"

function WaitForParentProcess(): Boolean;
var
  WaitPidText: String;
  PidInt: Integer;
  ProcessHandle: THandle;
  WaitResult: Cardinal;
begin
  Result := True;
  WaitPidText := Trim(ExpandConstant('{param:WAITPID|}'));
  if WaitPidText = '' then
    Exit;
  PidInt := StrToIntDef(WaitPidText, -1);
  if PidInt <= 0 then
  begin
    Result := False;
    Exit;
  end;
  ProcessHandle := OpenProcess(TEMHALO_SYNCHRONIZE, False, Cardinal(PidInt));
  if ProcessHandle <> 0 then
  begin
    WaitResult := WaitForSingleObject(ProcessHandle, 60000);
    CloseHandle(ProcessHandle);
    if WaitResult <> TEMHALO_WAIT_OBJECT_0 then
    begin
      if not WizardSilent() then
        MsgBox(CustomMessage('TemhaloStillRunning'), mbError, MB_OK);
      Result := False;
    end;
  end;
end;

function InitializeSetup(): Boolean;
var
  InstalledNumVer: String;
  InstalledPacked, CurrentPacked: Int64;
begin
  Result := False;
  if not WaitForParentProcess() then
    Exit;

  PreviousInstallDir := '';
  HasPreviousInstall := ReadRegisteredString('InstallLocation', PreviousInstallDir) and (PreviousInstallDir <> '');
  if HasPreviousInstall then
  begin
    if ReadRegisteredString('NumericVersion', InstalledNumVer) and (InstalledNumVer <> '') then
    begin
      if StrToVersion(InstalledNumVer, InstalledPacked) and StrToVersion('{#AppNumericVersion}', CurrentPacked) then
      begin
        if ComparePackedVersion(InstalledPacked, CurrentPacked) > 0 then
        begin
          if not WizardSilent() then
            MsgBox(CustomMessage('NewerVersionInstalled'), mbError, MB_OK);
          Exit;
        end;
      end;
    end;
  end;

  StreamDeckAvailable := DetectStreamDeck();
  Result := True;
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  { Les mises à jour conservent les choix mémorisés et sautent la page d'accueil. }
  Result := (PageID = wpWelcome) and HasPreviousInstall;
end;

procedure InitializeWizard();
var
  ImgW, RightEdge: Integer;
  SavedChoice: Cardinal;
  StreamDeckSelected: Boolean;
begin
  { Élargit l'image d'en-tête pour afficher le lockup horizontal [symbole] Temhalo. }
  RightEdge := WizardForm.WizardSmallBitmapImage.Left + WizardForm.WizardSmallBitmapImage.Width;
  ImgW := ScaleX(138);
  WizardForm.WizardSmallBitmapImage.Width := ImgW;
  WizardForm.WizardSmallBitmapImage.Left := RightEdge - ImgW;
  WizardForm.PageNameLabel.Width := WizardForm.WizardSmallBitmapImage.Left - WizardForm.PageNameLabel.Left - ScaleX(12);
  WizardForm.PageDescriptionLabel.Width := WizardForm.PageNameLabel.Width;

  { Masque la liste déroulante de type d'installation pour une page Composants épurée. }
  WizardForm.TypesCombo.Visible := False;
  WizardForm.ComponentsList.Top := WizardForm.TypesCombo.Top;
  WizardForm.ComponentsList.Height := WizardForm.ComponentsList.Height + ScaleY(28);

  { Restaure le choix précédent pour le raccourci Bureau. }
  if WizardForm.ComponentsList.Items.Count > 1 then
  begin
    if ReadRegisteredDWord('CreateDesktopShortcut', SavedChoice) and (SavedChoice = 0) then
      WizardForm.ComponentsList.Checked[1] := False;
  end;

  { Configure le composant Stream Deck (index 2). }
  if WizardForm.ComponentsList.Items.Count > 2 then
  begin
    if StreamDeckAvailable then
    begin
      StreamDeckSelected := True;
      if ReadRegisteredDWord('InstallStreamDeckPlugin', SavedChoice) then
        StreamDeckSelected := (SavedChoice <> 0);
      #ifdef TestRoot
        if TestPluginChoice = '1' then
          StreamDeckSelected := True
        else if TestPluginChoice = '0' then
          StreamDeckSelected := False;
      #endif
      WizardForm.ComponentsList.Checked[2] := StreamDeckSelected;
    end
    else
    begin
      WizardForm.ComponentsList.Checked[2] := False;
      WizardForm.ComponentsList.ItemEnabled[2] := False;
    end;
  end;

  #ifdef TestRoot
    if StreamDeckAvailable then
      SetIniString('Component', 'Available', '1', '{#TestRoot}\streamdeck-test.ini')
    else
      SetIniString('Component', 'Available', '0', '{#TestRoot}\streamdeck-test.ini');
    if (WizardForm.ComponentsList.Items.Count > 2) and WizardForm.ComponentsList.Checked[2] then
      SetIniString('Component', 'Selected', '1', '{#TestRoot}\streamdeck-test.ini')
    else
      SetIniString('Component', 'Selected', '0', '{#TestRoot}\streamdeck-test.ini');
    SetIniString('Handoff', 'Status', 'pending', '{#TestRoot}\streamdeck-test.ini');
  #endif
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if CurPageID = wpSelectComponents then
  begin
    WizardForm.NextButton.Caption := SetupMessage(msgButtonInstall);
    if (not StreamDeckAvailable) and (WizardForm.ComponentsList.Items.Count > 2) then
    begin
      WizardForm.ComponentsList.Checked[2] := False;
      WizardForm.ComponentsList.ItemEnabled[2] := False;
    end;
  end;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  TargetDir, ErrorMsg: String;
begin
  Result := '';
  TargetDir := ExpandConstant('{app}');
  if not ValidateInstallDirectory(TargetDir, WizardSilent(), ErrorMsg) then
  begin
    Result := ErrorMsg;
    Exit;
  end;
  if not PreflightOwnedPayload(TargetDir, WizardSilent(), ErrorMsg) then
  begin
    Result := ErrorMsg;
    Exit;
  end;
end;

procedure HandleStreamDeckHandoff();
var
  DesktopFlag, PluginFlag: Cardinal;
  PluginPackage: String;
  ErrorCode: Integer;
  Interactive: Boolean;
begin
  Interactive := not WizardSilent();
  #ifdef TestRoot
    if TestStreamDeckUi = '1' then
      Interactive := True;
  #endif

  if not Interactive then
  begin
    #ifdef TestRoot
      SetIniString('Handoff', 'Status', 'silent', '{#TestRoot}\streamdeck-test.ini');
    #endif
    Exit;
  end;

  if WizardIsComponentSelected('desktop') then
    DesktopFlag := 1
  else
    DesktopFlag := 0;
  RegWriteDWordValue(HKCU, '{#UNINSTALL_KEY}', 'CreateDesktopShortcut', DesktopFlag);

  if not StreamDeckAvailable then
  begin
    #ifdef TestRoot
      SetIniString('Handoff', 'Status', 'unavailable', '{#TestRoot}\streamdeck-test.ini');
    #endif
    Exit;
  end;

  if WizardIsComponentSelected('streamdeck') then
    PluginFlag := 1
  else
    PluginFlag := 0;
  RegWriteDWordValue(HKCU, '{#UNINSTALL_KEY}', 'InstallStreamDeckPlugin', PluginFlag);

  if PluginFlag = 0 then
  begin
    #ifdef TestRoot
      SetIniString('Handoff', 'Status', 'not-selected', '{#TestRoot}\streamdeck-test.ini');
    #endif
    Exit;
  end;

  PluginPackage := ExpandConstant('{app}\plugins\streamdeck\Temhalo.streamDeckPlugin');
  #ifdef TestRoot
    SetIniString('Handoff', 'Package', PluginPackage, '{#TestRoot}\streamdeck-test.ini');
    if TestStreamDeckMode = 'failure' then
      SetIniString('Handoff', 'Status', 'failed', '{#TestRoot}\streamdeck-test.ini')
    else
      SetIniString('Handoff', 'Status', 'opened', '{#TestRoot}\streamdeck-test.ini');
  #else
    if not ShellExec('open', PluginPackage, '', ExpandConstant('{app}'), SW_SHOWNORMAL, ewNoWait, ErrorCode) then
      MsgBox(FmtMessage(CustomMessage('StreamDeckOpenFailed'), [PluginPackage]), mbInformation, MB_OK);
  #endif
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    { Enregistre la version numérique après création de la clé de désinstallation Inno Setup. }
    RegWriteStringValue(HKCU, '{#UNINSTALL_KEY}', 'NumericVersion', '{#AppNumericVersion}');
    { Retire l'ancienne clé NSIS pour éviter un doublon dans Applications installées. }
    RegDeleteKeyIncludingSubkeys(HKCU, '{#LEGACY_NSIS_KEY}');
    HandleStreamDeckHandoff();
  end;
end;

function InitializeUninstall(): Boolean;
var
  InstallDir, RegisteredDir, ErrorMsg: String;
begin
  Result := False;
  InstallDir := RemoveBackslashUnlessRoot(ExpandConstant('{app}'));
  if not RegQueryStringValue(HKCU, '{#UNINSTALL_KEY}', 'InstallLocation', RegisteredDir) then
    Exit;
  if CompareText(RemoveBackslashUnlessRoot(RegisteredDir), InstallDir) <> 0 then
    Exit;
  if not ValidateInstallDirectory(InstallDir, UninstallSilent(), ErrorMsg) then
    Exit;
  if not PreflightOwnedPayload(InstallDir, UninstallSilent(), ErrorMsg) then
    Exit;
  Result := True;
end;
