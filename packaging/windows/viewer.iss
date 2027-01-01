#define AppId "GreenWojaKK.ViewerPlusPlus"
#define Payload "..\..\target\windows\payload"

[Setup]
AppId={#AppId}
AppName=Viewer++
AppPublisher=GreenWojaKK
AppPublisherURL=https://github.com/GreenWojaKK/Viewer-Plus-Plus
AppVersion={#AppVersion}
VersionInfoVersion={#AppVersion}.0
VersionInfoProductName=Viewer++
SetupIconFile=..\..\crates\viewer-app\assets\app.ico
SetupArchitecture=x64
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\Viewer++
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\viewer-app.exe
ChangesAssociations=yes
RestartApplications=no
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
OutputDir=..\..\target\windows
OutputBaseFilename=ViewerPlusPlus-{#AppVersion}-windows-x64-setup
#ifdef SignSetup
SignTool=viewer
SignedUninstaller=yes
#endif

[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "ko"; MessagesFile: "compiler:Languages\Korean.isl"

[Files]
Source: "{#Payload}\viewer-app.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\tpui-pdf.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\tpui-mermaid.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\tpui-hwp.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\tpui-syntax.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\vcruntime140.dll"; DestDir: "{app}"
Source: "{#Payload}\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Payload}\THIRD-PARTY-NOTICES.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\Viewer++"; Filename: "{app}\viewer-app.exe"; WorkingDir: "{app}"

[Registry]
; Register an Open with choice. Windows owns the user's default for each extension.
Root: HKCU; Subkey: "Software\Classes\{#AppId}"; ValueType: string; ValueData: "Viewer++"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\{#AppId}\DefaultIcon"; ValueType: string; ValueData: """{app}\viewer-app.exe"",0"
Root: HKCU; Subkey: "Software\Classes\{#AppId}\shell\open\command"; ValueType: string; ValueData: """{app}\viewer-app.exe"" ""%1"""
#define ExtFile FileOpen(AddBackslash(SourcePath) + "extensions.txt")
#if !ExtFile
  #error Cannot read extensions.txt
#endif
#sub RegisterExtension
  #define Ext Trim(FileRead(ExtFile))
  #if Ext != ""
Root: HKCU; Subkey: "Software\Classes\.{#Ext}"; Flags: uninsdeletekeyifempty
Root: HKCU; Subkey: "Software\Classes\.{#Ext}\OpenWithProgids"; ValueType: string; ValueName: "{#AppId}"; ValueData: ""; Flags: uninsdeletevalue uninsdeletekeyifempty
  #endif
#endsub
#for {0; !FileEof(ExtFile); 0} RegisterExtension
#call FileClose(ExtFile)
