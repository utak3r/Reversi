; SPDX-License-Identifier: MIT
; Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif

#ifndef AppBuild
  #define AppBuild "0"
#endif

#ifndef SourceDir
  #define SourceDir ".."
#endif

#define AppName "Reversi"
#define AppPublisher "Piotr 'utak3r' Borys"
#define AppExeName "Reversi.exe"

[Setup]
AppId={{8E4C7D2A-5F1B-4B9E-9A3C-6D2F1E8B4C70}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion} (build {#AppBuild})
AppPublisher={#AppPublisher}
VersionInfoVersion={#AppVersion}.{#AppBuild}
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersion}
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
AllowNoIcons=yes
LicenseFile={#SourceDir}\LICENSE
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#SourceDir}\installer_output
OutputBaseFilename=Reversi-{#AppVersion}-build{#AppBuild}-win64-setup
SetupIconFile={#SourceDir}\project\assets\icon.ico
UninstallDisplayIcon={app}\{#AppExeName}
WizardStyle=modern
Compression=lzma2/ultra64
SolidCompression=yes
DisableProgramGroupPage=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\game_release_build\Reversi.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\game_release_build\Reversi.pck"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\game_release_build\reversi_ai.release.winx86_64.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#SourceDir}\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\{#AppExeName}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#AppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(AppName, '&', '&&')}}"; Flags: nowait postinstall skipifsilent
