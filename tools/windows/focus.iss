; Inno Setup script for the Focus Windows installer (Focus-Setup-x64.exe).
;
; Compiled by tools/windows/build_installer.ps1 in GitHub Actions. Defines passed
; on the ISCC command line:
;   /DAppVersion=1.2.3        version shown in Apps & Features (git tag without "v")
;   /DSourceDir=<path>        the complete Flutter "Release" output directory
;   /DIconFile=<path>         app_icon.ico
;   /DOutputDir=<path>        where Focus-Setup-x64.exe is written
; Every file and sub-folder of SourceDir (focus.exe, flutter_windows.dll, plugin
; DLLs, the data\ folder, ...) is installed.

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef VersionNumeric
  #define VersionNumeric "0.0.0.0"
#endif
#ifndef SourceDir
  #error SourceDir is not defined. Pass /DSourceDir=<Flutter Release directory>
#endif
#ifndef IconFile
  #define IconFile "..\..\windows\runner\resources\app_icon.ico"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\dist"
#endif

#define AppName "Focus"
#define AppExe "focus.exe"
#define AppPublisher "Dhaymine"

[Setup]
; Never change AppId: Windows uses it to recognise upgrades and the uninstaller.
AppId={{D9E6BBC6-987E-4AF4-91C4-A18B8A3DABEB}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
VersionInfoVersion={#VersionNumeric}
VersionInfoProductName={#AppName}
VersionInfoDescription={#AppName} Setup
VersionInfoCompany={#AppPublisher}

; Program Files by default (admin install); the wizard's folder page lets users change it.
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableDirPage=no
DisableProgramGroupPage=yes
UsePreviousAppDir=yes

ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0

; Apps & Features entry + normal uninstall
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExe}
CreateUninstallRegKey=yes

; Look
SetupIconFile={#IconFile}
WizardStyle=modern
WizardImageFile=wizard-large.bmp
WizardSmallImageFile=wizard-small.bmp
ShowLanguageDialog=auto

; Output
OutputDir={#OutputDir}
OutputBaseFilename=Focus-Setup-x64
Compression=lzma2/ultra64
SolidCompression=yes

; Upgrades: close a running Focus instead of failing on locked files
CloseApplications=yes
RestartApplications=no
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "french";  MessagesFile: "compiler:Languages\French.isl"
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
; The whole Flutter Windows release directory, including data\ and every DLL.
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; WorkingDir: "{app}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExe}"; Description: "{cm:LaunchProgram,{#AppName}}"; WorkingDir: "{app}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Focus mode adds an outbound firewall rule named FOCUS_BLOCK. Remove it so that
; uninstalling never leaves programs blocked. Harmless when the rule does not exist.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""FOCUS_BLOCK"""; Flags: runhidden; RunOnceId: "RemoveFocusFirewallRule"
; Your tasks, history and settings live in your user profile and are kept on uninstall.
