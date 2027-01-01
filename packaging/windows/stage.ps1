# Prepare private copies so signing never modifies Cargo's shared output.
#requires -Version 7.0
param([string]$Tag)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$build = & "$root\scripts\build.ps1" -Tag $Tag
$payload = Join-Path $root 'target\windows\payload'
New-Item -ItemType Directory -Force -Path $payload | Out-Null
foreach ($name in $build.Files) {
    Copy-Item -LiteralPath "$($build.Directory)\$name" -Destination $payload -Force
}

# Use the app-local redistributable from the MSVC toolchain.
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$vs) { throw 'Visual Studio C++ tools are required.' }
$runtime = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT\vcruntime140.dll" -File |
    Sort-Object { $_.VersionInfo.FileVersionRaw } -Descending | Select-Object -First 1
if (!$runtime) { throw 'The x64 Visual C++ redistributable is missing.' }
Copy-Item -LiteralPath $runtime.FullName -Destination $payload -Force
Copy-Item -LiteralPath "$root\LICENSE" -Destination "$payload\LICENSE.txt" -Force
& "$PSScriptRoot\notices.ps1" | Set-Content -LiteralPath "$payload\THIRD-PARTY-NOTICES.txt" -Encoding utf8
Write-Host "Staged Viewer++ $($build.Version) in $payload"
