# Compile only the staged binaries. An optional ISCC signing command uses $f for the file.
#requires -Version 7.0
param([string]$SignTool)

$ErrorActionPreference = 'Stop'
$output = (Resolve-Path "$PSScriptRoot\..\..\target\windows").Path
$version = (Get-Item -LiteralPath "$output\payload\viewer-app.exe").VersionInfo.ProductVersion
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Expected a staged Viewer++ release version.' }
$iscc = & "$PSScriptRoot\compiler.ps1"
$options = @('/Q', "/DAppVersion=$version")
if ($SignTool) { $options += '/DSignSetup', "/Sviewer=$SignTool" }
& $iscc @options "$PSScriptRoot\viewer.iss" | Out-Host
if ($LASTEXITCODE) { throw 'Inno Setup compilation failed.' }
(Get-Item -LiteralPath "$output\ViewerPlusPlus-$version-windows-x64-setup.exe").FullName
