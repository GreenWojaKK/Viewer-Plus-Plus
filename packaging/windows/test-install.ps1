# Exercise the actual release installer. Never replace an existing user registration.
#requires -Version 7.0
param([Parameter(Mandatory)][string]$Installer, [switch]$Launch)

$ErrorActionPreference = 'Stop'
$installer = (Get-Item -LiteralPath $Installer).FullName
$payload = (Resolve-Path "$PSScriptRoot\..\..\target\windows\payload").Path
$version = (Get-Item -LiteralPath "$payload\viewer-app.exe").VersionInfo.ProductVersion
$id = 'GreenWojaKK.ViewerPlusPlus'
$classes = 'HKEY_CURRENT_USER\Software\Classes'
$uninstallKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\$($id)_is1"
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Viewer++.lnk'
$extensions = Get-Content -LiteralPath "$PSScriptRoot\extensions.txt"
$defaults = @{}

# Read the Unicode shell link directly, independent of the Windows ANSI code page.
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;

namespace ViewerTest {
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
    class ShellLink {}

    [ComImport, Guid("000214F9-0000-0000-C000-000000000046")]
    [InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IShellLinkW {
        void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path,
                     int capacity, IntPtr findData, uint flags);
    }

    public static class Shortcut {
        public static string Target(string shortcut) {
            var link = new ShellLink();
            try {
                ((IPersistFile)link).Load(shortcut, 0);
                var path = new StringBuilder(32768);
                ((IShellLinkW)link).GetPath(path, path.Capacity, IntPtr.Zero, 0);
                return path.ToString();
            } finally {
                Marshal.ReleaseComObject(link);
            }
        }
    }
}
'@

function Get-DefaultApp($Ext) {
    $choice = "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.$Ext\UserChoice"
    @([Microsoft.Win32.Registry]::GetValue($choice, 'ProgId', $null),
      [Microsoft.Win32.Registry]::GetValue("$classes\.$Ext", '', $null)) -join '|'
}

function Assert-Registration([bool]$Installed) {
    foreach ($path in $uninstallKey, $shortcut, "Registry::$classes\$id") {
        if ((Test-Path -LiteralPath $path) -ne $Installed) { throw "Unexpected registration: $path" }
    }
    foreach ($ext in $extensions) {
        $value = [Microsoft.Win32.Registry]::GetValue("$classes\.$ext\OpenWithProgids", $id, $null)
        if (($null -ne $value) -ne $Installed) { throw "Unexpected Open with entry: .$ext" }
        if ((Get-DefaultApp $ext) -cne $defaults[$ext]) { throw "Default app changed: .$ext" }
    }
}

function Invoke-Setup($File, $Options, $Log) {
    $argsList = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART {0} /LOG="{1}\{2}.log"' -f $Options, $logDir, $Log
    $p = Start-Process -FilePath $File -ArgumentList $argsList -WindowStyle Hidden -Wait -PassThru
    if ($p.ExitCode) { throw "$Log failed ($($p.ExitCode)). See $logDir\$Log.log" }
}

# Local interactive desktops can also exercise the installed app with isolated state.
function Test-Window {
    # PowerShell's CloseMainWindow ignores hidden windows. Match the test process only.
    Add-Type -Name Window -Namespace ViewerTest -MemberDefinition @'
[DllImport("user32.dll", CharSet=CharSet.Unicode)]
static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string className, string title);
[DllImport("user32.dll")]
static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint process);
[DllImport("user32.dll")]
static extern bool PostMessageW(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);
public static bool Close(uint process) {
    IntPtr hwnd = IntPtr.Zero;
    while ((hwnd = FindWindowEx(IntPtr.Zero, hwnd, "Zed::Window", null)) != IntPtr.Zero) {
        GetWindowThreadProcessId(hwnd, out uint owner);
        if (owner == process) return PostMessageW(hwnd, 0x0010, IntPtr.Zero, IntPtr.Zero); // WM_CLOSE
    }
    return false;
}
'@
    $sample = Join-Path $logDir 'release test.md'
    $events = "$logDir\Viewer++\usage-log\*.jsonl"
    Set-Content -LiteralPath $sample -Value '# Viewer++'
    $viewer = Start-Process -FilePath $app -ArgumentList ('"{0}"' -f $sample) -WorkingDirectory $dir -Environment @{ LOCALAPPDATA = $logDir } -WindowStyle Hidden -PassThru
    try {
        $deadline = [DateTime]::UtcNow.AddSeconds(20)
        do {
            Start-Sleep -Milliseconds 250
            if ($viewer.HasExited) { throw "Viewer++ exited early: $($viewer.ExitCode)" }
            $read = Get-Content -Path $events -ErrorAction SilentlyContinue | ConvertFrom-Json |
                Where-Object { $_.event -eq 'read' -and $_.file -eq $sample }
        } until ($read -or [DateTime]::UtcNow -gt $deadline)
        if (!$read) { throw 'Viewer++ did not read the sample document.' }
        if (![ViewerTest.Window]::Close($viewer.Id)) { throw 'The test window did not accept WM_CLOSE.' }
        if (!$viewer.WaitForExit(10000)) { throw 'Viewer++ did not close within 10 seconds.' }
        if ($viewer.ExitCode -ne 0) { throw "Viewer++ exited with $($viewer.ExitCode)." }
        Write-Host 'The installed viewer read a Markdown file and exited normally.'
    } finally {
        if (!$viewer.HasExited) { $viewer.Kill(); $viewer.WaitForExit() }
        $viewer.Dispose()
    }
}

foreach ($ext in $extensions) { $defaults[$ext] = Get-DefaultApp $ext }
Assert-Registration $false
$logDir = (New-Item -ItemType Directory -Path "$payload\..\test-$([guid]::NewGuid().ToString('N'))").FullName
$dir = Join-Path $logDir 'Viewer++ 설치 확인'
$app = Join-Path $dir 'viewer-app.exe'
$uninstaller = Join-Path $dir 'unins000.exe'
Write-Host "Installer logs: $logDir"
try {
    foreach ($pass in 'install', 'reinstall') {
        Invoke-Setup $installer ('/SP- /NOCLOSEAPPLICATIONS /DIR="{0}"' -f $dir) $pass
        Assert-Registration $true
        $entry = Get-ItemProperty -LiteralPath $uninstallKey
        if ($entry.DisplayVersion -ne $version -or $entry.UninstallString.Trim('"') -ne $uninstaller) {
            throw 'Incorrect version or uninstall path in Installed apps.'
        }
        $target = [ViewerTest.Shortcut]::Target($shortcut)
        if (!$target -or [IO.Path]::GetFullPath($target) -ne $app) {
            throw "Incorrect Start menu target '$target'. Expected '$app'."
        }
        $command = [Microsoft.Win32.Registry]::GetValue("$classes\$id\shell\open\command", '', $null)
        if ($command -ne ('"{0}" "%1"' -f $app)) { throw 'Incorrect Open with command.' }
        foreach ($file in Get-ChildItem -LiteralPath $payload -File) {
            $copy = Get-FileHash -LiteralPath (Join-Path $dir $file.Name)
            if ($copy.Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) { throw "Changed $($file.Name)" }
        }
        Write-Host "$pass passed for Viewer++ $version and $($extensions.Count) extensions."
    }
    if ($Launch) { Test-Window }
} finally {
    if (Test-Path -LiteralPath $uninstaller -PathType Leaf) {
        Invoke-Setup $uninstaller '' 'uninstall'
    }
}
Assert-Registration $false
if (Test-Path -LiteralPath $dir) { throw "Files remain in $dir" }
if ($Launch -and !(Test-Path "$logDir\Viewer++\usage-log\*.jsonl")) { throw 'Missing isolated app data.' }
Write-Host 'Uninstall passed. Files, shortcut and registrations removed. Defaults preserved.'
