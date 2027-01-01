<#
.SYNOPSIS
Builds Viewer++ and installs it in a folder apart from the build folder.

.DESCRIPTION
Builds viewer-app.exe, tpui-pdf.exe and tpui-mermaid.exe with Cargo, tpui-hwp.exe with Cargo from the TPUI checkout
next to this one, and tpui-syntax.exe with Go from that checkout, in release mode. Then copies them to the install folder,
%LOCALAPPDATA%\Programs\Viewer++ by default, and puts a Viewer++ shortcut on the desktop. Files opened from Windows
with Viewer++ as their app run from the install folder.

Viewer++ used to be installed as TPUI. The first run moves its data from %LOCALAPPDATA%\TPUI to
%LOCALAPPDATA%\Viewer++, points the Open with entry of viewer-app.exe at the new folder, and removes the old install
folder %LOCALAPPDATA%\Programs\TPUI.

Viewer++ must be closed: its executables cannot be replaced while it runs.

.EXAMPLE
.\scripts\release.ps1
.\scripts\release.ps1 -SkipBuild
#>
param(
    # Where Viewer++ is installed.
    [string]$Destination = (Join-Path $env:LOCALAPPDATA 'Programs\Viewer++'),
    # Where the shortcut goes.
    [string]$ShortcutFolder = [Environment]::GetFolderPath('Desktop'),
    # Installs what the build folder already holds.
    [switch]$SkipBuild,
    [switch]$NoShortcut
)

$ErrorActionPreference = 'Stop'
$oldInstall = Join-Path $env:LOCALAPPDATA 'Programs\TPUI'

# A Viewer++ process running from the new or the old install folder.
$installs = @([IO.Path]::GetFullPath($Destination), $oldInstall)
$running = @(Get-Process viewer-app, tpui-pdf, tpui-mermaid, tpui-hwp, tpui-syntax -ErrorAction SilentlyContinue |
        Where-Object { $path = $_.Path; $path -and ($installs | Where-Object { $path.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }) })
if ($running.Count -gt 0) {
    throw "Close Viewer++ and run again: $($running[0].Path) is running."
}

$build = & "$PSScriptRoot\build.ps1" -SkipBuild:$SkipBuild
New-Item -ItemType Directory -Force $Destination | Out-Null
foreach ($name in $build.Files) {
    Copy-Item (Join-Path $build.Directory $name) (Join-Path $Destination $name) -Force
}
$installed = Join-Path $Destination 'viewer-app.exe'
Write-Host "Installed Viewer++: $Destination"

# The data of the install named TPUI: its query log, usage log and message inbox.
$oldData = Join-Path $env:LOCALAPPDATA 'TPUI'
$data = Join-Path $env:LOCALAPPDATA 'Viewer++'
if ((Test-Path $oldData) -and -not (Test-Path $data)) {
    Move-Item $oldData $data
    Write-Host "Moved the data of the TPUI install to $data"
}
# Windows keeps the Open with command of an app by its executable's name.
$openCommand = 'HKCU:\Software\Classes\Applications\viewer-app.exe\shell\open\command'
if (Test-Path $openCommand) {
    Set-Item $openCommand -Value "`"$installed`" `"%1`""
    Write-Host "Open with runs $installed"
}
if ((Test-Path $oldInstall) -and -not $oldInstall.Equals([IO.Path]::GetFullPath($Destination), [StringComparison]::OrdinalIgnoreCase)) {
    Remove-Item $oldInstall -Recurse -Force
    Write-Host "Removed the TPUI install: $oldInstall"
}

if (-not $NoShortcut) {
    New-Item -ItemType Directory -Force $ShortcutFolder | Out-Null
    $link = Join-Path $ShortcutFolder 'Viewer++.lnk'
    # A new shortcut file, so Explorer reads the icon again.
    if (Test-Path $link) { Remove-Item $link -Force }
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($link)
    $shortcut.TargetPath = $installed
    $shortcut.WorkingDirectory = $Destination
    $shortcut.IconLocation = "$installed,0"
    $shortcut.Save()
    Write-Host "Shortcut: $link"
}

# Explorer keeps icons and app names by file path, so it is told that they changed.
Add-Type -Namespace ViewerPlusPlus -Name Shell -MemberDefinition '[DllImport("shell32.dll")] public static extern void SHChangeNotify(int eventId, uint flags, IntPtr item1, IntPtr item2);'
[ViewerPlusPlus.Shell]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero) # SHCNE_ASSOCCHANGED
