# Viewer++

English | [한국어](docs-translate/ko/README.md)

Viewer++ browses files in an explorer and tabs: source code, documents and structured data, each in a view of its own. It is built with [TPUI](https://github.com/GreenWojaKK/TPUI), whose views it shows; this repository holds the window around them, the explorer and file dialogs, and the build and installation of the app.

| Files | View and actions |
|---|---|
| Source code and configuration files | Line numbers, text selection and copy; syntax colors for Python, Go, Rust, JavaScript, TypeScript, C and C++ with HIP and CUDA, TOML, YAML, INI, Shell and PowerShell |
| Markdown | Formatted text, tables, code blocks, local images, links and text selection; Mermaid diagrams open in the image viewer |
| JSON and JSON Lines | Expandable trees, value paths and full values; key order, duplicate keys and number text are preserved |
| Parquet and SQLite tables or views | Data grid, schema, full values, find, typed filters, single-column sorting and storage structure |
| PDF | Pages fitted to the view width, rendered on Windows |
| HWP and HWPX | Pages of the PDF that `tpui-hwp` writes of the document, shown as PDF on Windows |

See [Viewer++ usage](usage.md) for controls, queries and editor integration.

## Build and run

Viewer++ is built for Windows first, then macOS. The Windows x64 build requires Visual Studio Build Tools 2022 (MSVC), the Windows SDK, the toolchain in [rust-toolchain.toml](rust-toolchain.toml) and Go 1.24 or later. It takes TPUI's components from a TPUI checkout next to this one, at `../TPUI`.

Run from the repository root:

```powershell
cargo build --release
cargo build --release --manifest-path ..\TPUI\crates\hwp\Cargo.toml --target-dir target
.\target\release\viewer-app.exe
```

Cargo builds `viewer-app.exe` with `tpui-pdf.exe` and `tpui-mermaid.exe`, the PDF and Mermaid workers, and from TPUI's `crates/hwp`, which has its own lock file, `tpui-hwp.exe`, which writes HWP and HWPX documents as PDF. With Go, TPUI's build also produces `tpui-core.exe`, which colors source files; without Go, source files display as plain text. The app starts these helpers from its own folder, so keep the executables together.

| Location | Role |
|---|---|
| [crates/viewer-app](crates/viewer-app/src/app.rs) | The window around TPUI's file tabs: toolbar, explorer, file dialogs, usage readings, and files handed over by a second start |

## License

The code in this repository is licensed under the [Apache License 2.0](LICENSE).

Dependencies follow their own licenses. TPUI, GPUI and arrow-rs are Apache License 2.0; rusqlite, pulldown-cmark and rhwp are MIT, the Go standard library in `tpui-core` is BSD, and the bundled SQLite is in the public domain. When distributing a built executable, include the license notices of these dependencies.
