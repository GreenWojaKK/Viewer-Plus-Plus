# Viewer++

English | [한국어](docs-translate/ko/README.md)

Viewer++ opens source code, documents and structured data in one window. It combines [TPUI](https://github.com/GreenWojaKK/TPUI)'s folder explorer and file tabs with file dialogs and a toolbar. Closing the last tab leaves the window open for the next file.

| Files | View and actions |
|---|---|
| Source code and configuration files | Line numbers, text selection and copy; syntax colors for Python, Go, Rust, JavaScript, TypeScript, C and C++ with HIP and CUDA, TOML, YAML, INI, Shell and PowerShell |
| Markdown | Formatted text, tables, code blocks, local images, links and text selection; Mermaid diagrams open in the image viewer |
| JSON and JSON Lines | Expandable trees, value paths and full values; key order, duplicate keys and number text are preserved |
| Parquet and SQLite tables or views | Data grid, schema, full values, find, typed filters, single-column sorting and storage structure |
| PDF | Pages fitted to the view width, rendered on Windows |
| HWP and HWPX | Pages of the PDF that `tpui-hwp` writes of the document, shown as PDF on Windows |

See [Viewer++ usage](usage.md) for controls, queries and editor integration.

## Install on Windows x64

For a published version, download `ViewerPlusPlus-<version>-windows-x64-setup.exe` and its `.sha256` file from [Releases](https://github.com/GreenWojaKK/Viewer-Plus-Plus/releases). The installer is unsigned. Compare the result of `Get-FileHash <installer>` with the published checksum before running it.

Close Viewer++ before updating. Setup installs for the current user in `%LOCALAPPDATA%\Programs\Viewer++`, adds a Start menu shortcut and lists Viewer++ under **Open with**. Existing default apps stay in place. Uninstall from **Settings → Apps → Installed apps**. Viewer++ keeps your data in `%LOCALAPPDATA%\Viewer++`.

## Build and run

Viewer++ is built for Windows first, then macOS. The Windows x64 build requires Visual Studio Build Tools 2022 (MSVC), the Windows SDK, the toolchain in [rust-toolchain.toml](rust-toolchain.toml) and Go 1.24 or later. It takes TPUI's components from a TPUI checkout next to this one, at `../TPUI`.

Run from the repository root:

```powershell
$target = (cargo metadata --format-version 1 --no-deps | ConvertFrom-Json).target_directory
cargo build --release
cargo build --release --manifest-path ..\TPUI\workers\hwp\Cargo.toml --target-dir $target
& (Join-Path $target 'release\viewer-app.exe')
```

The app build produces `viewer-app.exe`, `tpui-pdf.exe` and `tpui-mermaid.exe`. The separate HWP build produces `tpui-hwp.exe` for HWP and HWPX conversion. With Go, TPUI's build also produces `tpui-syntax.exe`, which colors source files; without Go, source files display as plain text. The app starts these helpers from its own folder, so keep the executables together.

See [Architecture](architecture.md) for window and file ownership.

## Windows releases

Use PowerShell 7.4 or later from the repository root. [Stage](packaging/windows/stage.ps1) collects the programs, runtime and notices. [Setup](packaging/windows/setup.ps1) downloads a checksum-pinned portable Inno Setup compiler on first use and writes the installer under `target\windows`.

```powershell
.\packaging\windows\stage.ps1
$installer = .\packaging\windows\setup.ps1
.\packaging\windows\test-install.ps1 -Installer $installer -Launch
```

The test uses a separate folder and the current user's Windows registrations. It stops if Viewer++ is already registered. Omit `-Launch` on a machine without an interactive desktop.

Run [Windows release](.github/workflows/windows-release.yml) manually to obtain a tested artifact. Pushing a tag matching the Cargo version (e.g. `v0.1.0`) also publishes the installer and SHA-256 checksum. The workflow uses TPUI's `main` by default. Set the repository variable `TPUI_REV` to pin a commit containing `workers/hwp` and `workers/syntax`.

For signing, sign the five EXEs in `target\windows\payload` between staging and compilation. Pass an Inno Setup signing command to `setup.ps1 -SignTool` to sign the uninstaller and setup. Finish any external installer signing before testing and hashing.

## License

The code in this repository is licensed under the [Apache License 2.0](LICENSE).

Dependencies follow their own licenses. TPUI, GPUI and arrow-rs are Apache License 2.0; rusqlite, pulldown-cmark and rhwp are MIT, the Go standard library in `tpui-syntax` is BSD, and the bundled SQLite is in the public domain. When distributing a built executable, include the license notices of these dependencies.
