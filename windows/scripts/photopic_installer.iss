; PhotoPic Windows 10/11 (x64) One-Click Installer (Inno Setup 6)
; Installs per-user under %LOCALAPPDATA%\Programs\PhotoPic (no UAC admin prompt needed,
; and allows seamless OTA cloud auto-updates without permission errors).

#ifndef MyAppVersion
  #define MyAppVersion "2.6.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\dist\PhotoPic-Windows"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\dist"
#endif
#ifndef IconFile
  #define IconFile "..\assets\AppIcon.ico"
#endif

[Setup]
AppId={{B4A8D6E2-91F3-4E2A-9B0C-7C5D8E9A1F21}
AppName=PhotoPic
AppVersion={#MyAppVersion}
AppVerName=PhotoPic {#MyAppVersion}
AppPublisher=Kairos Visuals
AppPublisherURL=https://github.com/stevensb2003-afk/PhotoPic
AppSupportURL=https://github.com/stevensb2003-afk/PhotoPic/releases
DefaultDirName={autopf}\PhotoPic
DefaultGroupName=PhotoPic
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
#if VER >= 0x06030000
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#else
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
#endif
OutputDir={#OutputDir}
OutputBaseFilename=PhotoPic-Windows-Setup
SetupIconFile={#IconFile}
UninstallDisplayIcon={app}\PhotoPic.exe
Compression=lzma2/normal
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
RestartApplications=no
ShowLanguageDialog=auto

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\PhotoPic"; Filename: "{app}\PhotoPic.exe"
Name: "{autodesktop}\PhotoPic"; Filename: "{app}\PhotoPic.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\PhotoPic.exe"; Description: "{cm:LaunchProgram,PhotoPic}"; Flags: nowait postinstall skipifsilent
