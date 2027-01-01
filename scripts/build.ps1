# Build the five Viewer++ programs. Both installation paths use this list.
param([switch]$SkipBuild, [string]$Tag)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$tpui = Join-Path (Split-Path -Parent $root) 'TPUI'
$files = 'viewer-app.exe', 'tpui-pdf.exe', 'tpui-mermaid.exe', 'tpui-hwp.exe', 'tpui-syntax.exe'

function Invoke-Build([scriptblock]$Command) {
    & $Command | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Build failed: $Command" }
}

Push-Location -LiteralPath $root
$previousCgo = $env:CGO_ENABLED
try {
    $metadata = cargo metadata --format-version 1 --no-deps --locked | ConvertFrom-Json
    if (!$metadata.target_directory) { throw 'Cargo did not name the build folder.' }
    $version = ($metadata.packages | Where-Object name -eq 'viewer-app').version
    if ($Tag -and $Tag -cne "v$version") { throw "Expected tag v$version, got $Tag." }
    $target = $metadata.target_directory
    $built = Join-Path $target 'release'
    if (!$SkipBuild) {
        Invoke-Build { cargo build --release --locked -p viewer-app --bins }
        Invoke-Build { cargo build --release --locked --manifest-path "$tpui\workers\hwp\Cargo.toml" --target-dir $target }
        # TPUI allows plain text when Go is unavailable. A release must include the syntax worker.
        $env:CGO_ENABLED = '0'
        Invoke-Build { go -C "$tpui\workers\syntax" build -trimpath '-ldflags=-s -w' -o "$built\tpui-syntax.exe" . }
    }
    foreach ($name in $files) {
        if (!(Test-Path -LiteralPath "$built\$name" -PathType Leaf)) { throw "Missing $built\$name" }
    }
    [pscustomobject]@{ Directory = $built; Files = $files; Version = $version }
} finally {
    $env:CGO_ENABLED = $previousCgo
    Pop-Location
}
