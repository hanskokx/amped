; Inno Setup script for the Windows installer.
;
;   iscc /DAppVersion=0.1.0 /DArch=x64compatible /DArchLabel=x64 \
;        /DSourceDir=..\..\build\windows\x64\runner\Release amped.iss
;
; Arch is Inno Setup's name for the architecture (x64compatible or arm64),
; ArchLabel what the installer's file name says.
#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef Arch
  #define Arch "x64compatible"
#endif
#ifndef ArchLabel
  #define ArchLabel "x64"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif

[Setup]
AppId={{6E0C2B7D-5D43-4A57-9B1B-2C8D8D3F1A90}
AppName=Amped
AppVersion={#AppVersion}
AppPublisher=Hans Kokx
DefaultDirName={autopf}\Amped
DefaultGroupName=Amped
UninstallDisplayIcon={app}\amped.exe
SetupIconFile=..\runner\resources\app_icon.ico
OutputDir=..\..\build\installer
OutputBaseFilename=Amped-{#AppVersion}-windows-{#ArchLabel}-setup
ArchitecturesAllowed={#Arch}
ArchitecturesInstallIn64BitMode={#Arch}
Compression=lzma2
SolidCompression=yes
PrivilegesRequiredOverridesAllowed=dialog
WizardStyle=modern

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{group}\Amped"; Filename: "{app}\amped.exe"
Name: "{autodesktop}\Amped"; Filename: "{app}\amped.exe"; Tasks: desktopicon

[Registry]
; amped://studio?... opens the visualizer studio, from the website's.
Root: HKA; Subkey: "Software\Classes\amped"; ValueType: string; ValueData: "URL:Amped"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\amped"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKA; Subkey: "Software\Classes\amped\shell\open\command"; ValueType: string; ValueData: """{app}\amped.exe"" ""%1"""

; The skin thumbnail provider's class. The app registers it for the user too
; (lib/src/platform/file_types.dart), but Explorer running elevated, as it does
; with UAC off, does not see a user's classes. Which extensions use it stays the
; app's to say, so its setting for skin icons still turns them off.
Root: HKA; Subkey: "Software\Classes\CLSID\{{BCFF163F-3A50-41F1-BB4A-15B2298A603B}"; ValueType: string; ValueData: "Amped skin thumbnail provider"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\CLSID\{{BCFF163F-3A50-41F1-BB4A-15B2298A603B}\InprocServer32"; ValueType: string; ValueData: "{app}\amped_skin_preview.dll"
Root: HKA; Subkey: "Software\Classes\CLSID\{{BCFF163F-3A50-41F1-BB4A-15B2298A603B}\InprocServer32"; ValueType: string; ValueName: "ThreadingModel"; ValueData: "Apartment"

; Who made a skin, in Explorer's details pane. The property system reads only
; the machine's registry, so this is there only for an install for all users.
Root: HKLM; Subkey: "Software\Classes\CLSID\{{3C7E1A52-8D4B-4F6A-9C21-5B0E7F2D9A14}"; ValueType: string; ValueData: "Amped skin property handler"; Flags: uninsdeletekey; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\CLSID\{{3C7E1A52-8D4B-4F6A-9C21-5B0E7F2D9A14}\InprocServer32"; ValueType: string; ValueData: "{app}\amped_skin_preview.dll"; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\CLSID\{{3C7E1A52-8D4B-4F6A-9C21-5B0E7F2D9A14}\InprocServer32"; ValueType: string; ValueName: "ThreadingModel"; ValueData: "Apartment"; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Microsoft\Windows\CurrentVersion\PropertySystem\PropertyHandlers\.wsz"; ValueType: string; ValueData: "{{3C7E1A52-8D4B-4F6A-9C21-5B0E7F2D9A14}"; Flags: uninsdeletekey; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\SystemFileAssociations\.wsz"; ValueType: string; ValueName: "PreviewDetails"; ValueData: "prop:System.Author;System.Size;System.DateModified"; Flags: uninsdeletevalue; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\SystemFileAssociations\.wsz"; ValueType: string; ValueName: "FullDetails"; ValueData: "prop:System.ItemNameDisplay;System.Author;System.ItemTypeText;System.Size;System.DateModified"; Flags: uninsdeletevalue; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Microsoft\Windows\CurrentVersion\PropertySystem\PropertyHandlers\.wal"; ValueType: string; ValueData: "{{3C7E1A52-8D4B-4F6A-9C21-5B0E7F2D9A14}"; Flags: uninsdeletekey; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\SystemFileAssociations\.wal"; ValueType: string; ValueName: "PreviewDetails"; ValueData: "prop:System.Author;System.Size;System.DateModified"; Flags: uninsdeletevalue; Check: IsAdminInstallMode
Root: HKLM; Subkey: "Software\Classes\SystemFileAssociations\.wal"; ValueType: string; ValueName: "FullDetails"; ValueData: "prop:System.ItemNameDisplay;System.Author;System.ItemTypeText;System.Size;System.DateModified"; Flags: uninsdeletevalue; Check: IsAdminInstallMode

; AutoPlay: Amped is offered when an audio CD is put in. Windows starts it with
; the drive's root (E:\) as the argument.
Root: HKA; Subkey: "Software\Classes\AmpedPlayAudioCD\shell\play\command"; ValueType: string; ValueData: """{app}\amped.exe"" ""%1"""; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\AmpedPlayAudioCD"; ValueType: string; ValueName: "Action"; ValueData: "Play audio CD"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\AmpedPlayAudioCD"; ValueType: string; ValueName: "Provider"; ValueData: "Amped"
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\AmpedPlayAudioCD"; ValueType: string; ValueName: "DefaultIcon"; ValueData: "{app}\amped.exe,0"
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\AmpedPlayAudioCD"; ValueType: string; ValueName: "InvokeProgID"; ValueData: "AmpedPlayAudioCD"
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\Handlers\AmpedPlayAudioCD"; ValueType: string; ValueName: "InvokeVerb"; ValueData: "play"
Root: HKA; Subkey: "Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers\EventHandlers\PlayCDAudioOnArrival"; ValueType: string; ValueName: "AmpedPlayAudioCD"; ValueData: ""; Flags: uninsdeletevalue

[Run]
Filename: "{app}\amped.exe"; Description: "Start Amped"; Flags: nowait postinstall skipifsilent
