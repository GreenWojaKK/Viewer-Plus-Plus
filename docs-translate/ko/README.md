# Viewer++

[English](../../README.md) | 한국어

Viewer++는 소스 코드, 문서, 구조화 데이터를 탐색기와 탭에서 보여 준다. [TPUI](https://github.com/GreenWojaKK/TPUI)의 탐색기와 파일 뷰어를 한 창에 배치한다. 마지막 탭을 닫아도 같은 창에서 다른 파일을 열 수 있다.

| 파일 | 화면과 동작 |
|---|---|
| 소스 코드와 설정 파일 | 줄 번호, 텍스트 선택과 복사. Python, Go, Rust, JavaScript, TypeScript, C·C++(HIP·CUDA 포함), TOML, YAML, INI, Shell, PowerShell 구문 색상 |
| Markdown | 서식 있는 텍스트, 표, 코드 블록, 로컬 이미지, 링크, 텍스트 선택. Mermaid 다이어그램은 이미지 뷰어로 연다 |
| JSON과 JSON Lines | 펼치는 트리, 값 경로, 전체 값. 키 순서·중복 키·숫자 표기를 보존한다 |
| Parquet과 SQLite 테이블·뷰 | 데이터 그리드, 스키마, 전체 값, 찾기, 타입별 필터, 단일 열 정렬, 저장 구조 |
| PDF | Windows에서 렌더링한 페이지를 뷰 너비에 맞춰 표시 |
| HWP·HWPX | `tpui-hwp`가 문서로 쓴 PDF의 페이지를 Windows에서 PDF처럼 표시 |

조작, 질의, 편집기 연동은 [Viewer++ 사용법](../../docs-translate/ko/usage.md)을 참조한다.

## Windows x64 설치

[Releases](https://github.com/GreenWojaKK/Viewer-Plus-Plus/releases)에서 `ViewerPlusPlus-<version>-windows-x64-setup.exe`와 `.sha256` 파일을 받는다. 설치 파일은 서명되지 않았다. 실행 전에 `Get-FileHash <설치 파일>` 결과를 공개된 체크섬과 대조한다.

업데이트 전에는 Viewer++를 닫는다. 현재 사용자 계정의 `%LOCALAPPDATA%\Programs\Viewer++`에 설치하고 시작 메뉴와 **연결 프로그램** 목록에 Viewer++를 추가한다. 기존 기본 앱은 유지한다. **설정 → 앱 → 설치된 앱**에서 제거해도 `%LOCALAPPDATA%\Viewer++`의 사용자 데이터는 남는다.

## 빌드와 실행

Viewer++는 Windows를 먼저, 그다음 macOS를 기준으로 만든다. Windows x64 빌드에는 Visual Studio Build Tools 2022(MSVC), Windows SDK, [rust-toolchain.toml](../../rust-toolchain.toml)의 toolchain, Go 1.24 이상이 필요하다. TPUI 컴포넌트는 이 저장소 옆의 TPUI checkout(`../TPUI`)에서 가져온다.

저장소 루트에서 실행한다.

```powershell
$target = (cargo metadata --format-version 1 --no-deps | ConvertFrom-Json).target_directory
cargo build --release
cargo build --release --manifest-path ..\TPUI\workers\hwp\Cargo.toml --target-dir $target
& (Join-Path $target 'release\viewer-app.exe')
```

Cargo는 `viewer-app.exe`와 PDF·Mermaid worker인 `tpui-pdf.exe`, `tpui-mermaid.exe`를 빌드하고, 자기 lock 파일을 가진 TPUI `workers/hwp`에서 HWP·HWPX 문서를 PDF로 쓰는 `tpui-hwp.exe`를 빌드한다. Go가 있으면 TPUI 빌드가 소스 파일에 색을 입히는 `tpui-syntax.exe`도 만들고, 없으면 소스 파일을 일반 텍스트로 표시한다. 앱은 이 보조 프로그램들을 자기 폴더에서 시작하므로 실행 파일들을 함께 둔다.

창과 파일 뷰어의 관계는 [아키텍처](../../architecture.md)에서 확인한다.

## Windows 릴리즈

저장소 루트에서 PowerShell 7.4 이상으로 실행한다. [stage.ps1](../../packaging/windows/stage.ps1)은 실행 파일, 런타임, 라이선스 고지를 모은다. [setup.ps1](../../packaging/windows/setup.ps1)은 처음 실행할 때 Inno Setup 컴파일러를 받아 체크섬을 확인하고 `target\windows`에 설치 파일을 만든다.

```powershell
.\packaging\windows\stage.ps1
$installer = .\packaging\windows\setup.ps1
.\packaging\windows\test-install.ps1 -Installer $installer -Launch
```

테스트는 별도 폴더와 현재 사용자의 Windows 등록 정보를 사용한다. Viewer++가 이미 등록돼 있으면 시작 전에 중단한다. 데스크톱을 사용할 수 없는 환경에서는 `-Launch`를 생략한다.

[Windows release](../../.github/workflows/windows-release.yml)를 수동 실행하면 검증한 파일을 내려받을 수 있다. Cargo 버전과 일치하는 태그(예를 들어 `v0.1.0`)를 push하면 설치 파일과 SHA-256 체크섬을 Releases에 게시한다. 기본값은 TPUI의 `main`이다. 특정 버전을 쓰려면 `workers/hwp`와 `workers/syntax`가 있는 커밋을 저장소 변수 `TPUI_REV`에 지정한다.

서명할 때는 설치 파일을 만들기 전에 `target\windows\payload`의 EXE 5개에 서명한다. `setup.ps1 -SignTool`에 Inno Setup 서명 명령을 전달하면 제거 프로그램과 설치 파일에 서명한다. 외부에서 설치 파일에 서명할 때도 서명을 마친 파일로 설치 테스트와 체크섬 계산을 진행한다.

## 라이선스

이 저장소의 코드는 [Apache License 2.0](../../LICENSE)을 따른다.

의존성에는 각각의 라이선스가 적용된다. TPUI, GPUI, arrow-rs는 Apache License 2.0, rusqlite, pulldown-cmark, rhwp는 MIT, `tpui-syntax`에 들어가는 Go 표준 라이브러리는 BSD이며, 번들된 SQLite는 퍼블릭 도메인이다. 빌드된 실행 파일을 배포할 때는 이 의존성의 라이선스 고지를 포함한다.
