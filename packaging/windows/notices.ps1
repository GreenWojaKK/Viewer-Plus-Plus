# Emit package credits and deduplicate identical license texts across both workspaces.
#requires -Version 7.0
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
Push-Location -LiteralPath $root
try {
    $packages = foreach ($manifest in 'Cargo.toml', '..\TPUI\workers\hwp\Cargo.toml') {
        $json = cargo metadata --locked --format-version 1 --filter-platform x86_64-pc-windows-msvc --manifest-path $manifest
        if ($LASTEXITCODE) { throw "Cannot read dependencies of $manifest." }
        ($json | ConvertFrom-Json -AsHashtable -Depth 100).packages
    }
    'Third-party notices for Viewer++'
    'SQLite is in the public domain. vcruntime140.dll is the Microsoft Visual C++ runtime.'
    'Go standard library (tpui-syntax)'
    Get-Content -LiteralPath (Join-Path (go env GOROOT) 'LICENSE') -Raw

    Get-Content -LiteralPath "$PSScriptRoot\NOTICE.txt" -Raw
    $texts = [Collections.Generic.Dictionary[string,int]]::new()
    foreach ($pkg in ($packages | Sort-Object id -Unique)) {
        if ($pkg.name -eq 'viewer-app') { continue }
        $dir = Split-Path -Parent $pkg.manifest_path
        $files = @([IO.Directory]::GetFiles($dir) -match '[\\/](licen[cs]e|copying|unlicense|notice)([._-].*)?$')
        if ($pkg.license_file) { $files += [IO.Path]::GetFullPath($pkg.license_file, $dir) }
        if (!$files -and $pkg.license -match 'Apache-2\.0') {
            $files += (Resolve-Path '..\TPUI\LICENSE').Path
        }
        $refs = foreach ($file in ($files | Sort-Object -Unique)) {
            $body = [IO.File]::ReadAllText($file).Trim()
            if (!$texts.ContainsKey($body)) { $texts.Add($body, $texts.Count + 1) }
            "[$($texts[$body])]"
        }
        "$($pkg.name) $($pkg.version)  $($pkg.license)  $($pkg.repository)  $($refs -join ' ')"
        if (!$refs) { $pkg.authors -join ', ' }
    }
    foreach ($entry in ($texts.GetEnumerator() | Sort-Object Value)) {
        ''
        "[$($entry.Value)]"
        $entry.Key
    }
} finally {
    Pop-Location
}
