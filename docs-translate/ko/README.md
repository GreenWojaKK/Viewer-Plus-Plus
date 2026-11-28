# Viewer++

[English](../../README.md) | 한국어

Viewer++는 탐색기와 탭으로 파일을 둘러본다. 소스 코드, 문서, 구조화 데이터를 각자의 화면으로 보여 준다. [TPUI](https://github.com/GreenWojaKK/TPUI)로 만들었고 그 화면을 보여 주며, 이 저장소는 화면을 둘러싼 창, 탐색기와 파일 대화 상자, 앱의 빌드와 설치를 담는다.

| 파일 | 화면과 동작 |
|---|---|
| 소스 코드와 설정 파일 | 줄 번호, 텍스트 선택과 복사. Python, Go, Rust, JavaScript, TypeScript, C·C++(HIP·CUDA 포함), TOML, YAML, INI, Shell, PowerShell 구문 색상 |
| Markdown | 서식 있는 텍스트, 표, 코드 블록, 로컬 이미지, 링크, 텍스트 선택. Mermaid 다이어그램은 이미지 뷰어로 연다 |
| JSON과 JSON Lines | 펼치는 트리, 값 경로, 전체 값. 키 순서·중복 키·숫자 표기를 보존한다 |
| Parquet과 SQLite 테이블·뷰 | 데이터 그리드, 스키마, 전체 값, 찾기, 타입별 필터, 단일 열 정렬, 저장 구조 |
| PDF | Windows에서 렌더링한 페이지를 뷰 너비에 맞춰 표시 |
| HWP·HWPX | `tpui-hwp`가 문서로 쓴 PDF의 페이지를 Windows에서 PDF처럼 표시 |

조작, 질의, 편집기 연동은 [Viewer++ 사용법](../../docs-translate/ko/usage.md)을 참조한다.

## 빌드와 실행

Viewer++는 Windows를 먼저, 그다음 macOS를 기준으로 만든다. Windows x64 빌드에는 Visual Studio Build Tools 2022(MSVC), Windows SDK, [rust-toolchain.toml](../../rust-toolchain.toml)의 toolchain, Go 1.24 이상이 필요하다. TPUI 컴포넌트는 이 저장소 옆의 TPUI checkout(`../TPUI`)에서 가져온다.

저장소 루트에서 실행한다.

```powershell
cargo build --release
cargo build --release --manifest-path ..\TPUI\crates\hwp\Cargo.toml --target-dir target
.\target\release\viewer-app.exe
```

Cargo는 `viewer-app.exe`와 PDF·Mermaid worker인 `tpui-pdf.exe`, `tpui-mermaid.exe`를 빌드하고, 자기 lock 파일을 가진 TPUI `crates/hwp`에서 HWP·HWPX 문서를 PDF로 쓰는 `tpui-hwp.exe`를 빌드한다. Go가 있으면 TPUI 빌드가 소스 파일에 색을 입히는 `tpui-core.exe`도 만들고, 없으면 소스 파일을 일반 텍스트로 표시한다. 앱은 이 보조 프로그램들을 자기 폴더에서 시작하므로 실행 파일들을 함께 둔다.

| 위치 | 역할 |
|---|---|
| [crates/viewer-app](../../crates/viewer-app/src/app.rs) | TPUI 파일 탭을 둘러싼 창. 도구 모음, 탐색기, 파일 대화 상자, 사용량 측정, 두 번째 실행이 넘긴 파일 |

## 라이선스

이 저장소의 코드는 [Apache License 2.0](../../LICENSE)을 따른다.

의존성에는 각각의 라이선스가 적용된다. TPUI, GPUI, arrow-rs는 Apache License 2.0, rusqlite, pulldown-cmark, rhwp는 MIT, `tpui-core`에 들어가는 Go 표준 라이브러리는 BSD이며, 번들된 SQLite는 퍼블릭 도메인이다. 빌드된 실행 파일을 배포할 때는 이 의존성의 라이선스 고지를 포함한다.
