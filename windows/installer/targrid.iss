; Targrid per-user installer (ADR-0054). Compiled only by
; `mise run package:release`, which passes every define below with /D.
;
; Invariants asserted by test/tool/release/installer_script_test.dart:
; - PrivilegesRequired=lowest with no override, default {autopf}\Targrid.
; - Targrid's fixed AppId is separate from Blackgrid's.
; - Every [Files] entry carries ignoreversion, so any version replaces every
;   bundled file.
; - No [InstallDelete], [UninstallDelete], or [UninstallRun].
; - The only installer code checks the destination before writing files.

#ifndef AppVersion
  #error AppVersion must be defined (the SemVer display version)
#endif
#ifndef FileVersion
  #error FileVersion must be defined (major.minor.patch.build)
#endif
#ifndef SourceDir
  #error SourceDir must be defined (absolute path of the Release bundle)
#endif
#ifndef NoticesFile
  #error NoticesFile must be defined (absolute path of THIRD_PARTY_NOTICES.md)
#endif
#ifndef OutputDir
  #error OutputDir must be defined (absolute path of build/release)
#endif
#ifndef OutputBaseFilename
  #error OutputBaseFilename must be defined
#endif

[Setup]
AppId={{364E4006-9FA2-44A3-81FC-D7ADCF833EF2}
AppName=Targrid
AppVersion={#AppVersion}
AppVerName=Targrid {#AppVersion}
AppPublisher=Nikolay Bochev
VersionInfoVersion={#FileVersion}
DefaultDirName={autopf}\Targrid
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0
CloseApplications=yes
RestartApplications=no
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\targrid.exe
UninstallDisplayName=Targrid
WizardStyle=modern
OutputDir={#OutputDir}
OutputBaseFilename={#OutputBaseFilename}
Compression=lzma2/max
SolidCompression=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#NoticesFile}"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\Targrid"; Filename: "{app}\targrid.exe"
Name: "{autodesktop}\Targrid"; Filename: "{app}\targrid.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\targrid.exe"; Description: "{cm:LaunchProgram,Targrid}"; Flags: postinstall nowait skipifsilent unchecked

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Target, Profile, ShortProfile: String;
  Index: Integer;
begin
  Result := '';
  Target := RemoveBackslashUnlessRoot(ExpandFileName(PathNormalizeSlashes(WizardDirValue)));
  if FileExists(AddBackslash(Target) + 'blackgrid.exe') then
  begin
    Result := 'This folder contains Blackgrid. Choose a different folder for Targrid.';
    Log(Result);
    Exit;
  end;

  for Index := 0 to 1 do
  begin
    if Index = 0 then
      Profile := ExpandConstant('{localappdata}\Blackgrid')
    else
      Profile := ExpandConstant('{localappdata}\Targrid');

    if SameText(Target, Profile) or PathStartsWith(Target, AddBackslash(Profile), True) then
      Result := 'Choose a program folder outside the Blackgrid and Targrid data folders.';
    ShortProfile := GetShortName(Profile);
    if ShortProfile <> '' then
      if SameText(Target, ShortProfile) or PathStartsWith(Target, AddBackslash(ShortProfile), True) then
        Result := 'Choose a program folder outside the Blackgrid and Targrid data folders.';
    if Result <> '' then
    begin
      Log(Result);
      Exit;
    end;
  end;
end;
