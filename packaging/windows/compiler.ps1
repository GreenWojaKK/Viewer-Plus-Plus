# Install a pinned, portable Inno Setup compiler without changing the user's toolchain.
$ErrorActionPreference = 'Stop'
$tools = Join-Path $PSScriptRoot '..\..\target\tools'
$compiler = Join-Path $tools 'inno-7.1.1'
$iscc = Join-Path $compiler 'ISCC.exe'
if (!(Test-Path -LiteralPath $iscc)) {
    New-Item -ItemType Directory -Force -Path $tools | Out-Null
    $setup = Join-Path $tools 'innosetup-7.1.1-x64.exe'
    Invoke-WebRequest 'https://github.com/jrsoftware/issrc/releases/download/is-7_1_1/innosetup-7.1.1-x64.exe' -OutFile $setup
    if ((Get-FileHash $setup).Hash -ne '8a5a6711c3766a6e5fb74f280ba0e3551e719ce94538d901fdbd1f8f9920b3f0') {
        throw 'Unexpected Inno Setup installer checksum.'
    }
    $process = Start-Process -FilePath $setup -ArgumentList "/PORTABLE=1 /CURRENTUSER /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /NOICONS /DIR=`"$compiler`"" -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -or !(Test-Path -LiteralPath $iscc)) { throw 'Could not extract Inno Setup.' }
}
(Resolve-Path -LiteralPath $iscc).Path
