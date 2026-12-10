<p align="center"><img src="assets/logo.png" width="120" alt="zjt logo"></p>

<h1 align="center">zjt</h1>

<p align="center"><strong>AI 시대의 스위스 아미 나이프.</strong></p>

<p align="center">여러 AI CLI를 하나의 진입점으로. 하나의 tmux 세션, 머신을 넘어 따라오는 상태, 스코프별 쓰기 임대를 통해 두 에이전트가 같은 곳을 동시에 편집하지 않습니다.</p>

<p align="center">
  <img alt="license: MIT" src="https://img.shields.io/badge/license-MIT-blue">
  <img alt="bash 3.2+" src="https://img.shields.io/badge/bash-3.2%2B-4EAA25">
  <img alt="platforms: Linux, macOS, WSL" src="https://img.shields.io/badge/platforms-Linux%20%7C%20macOS%20%7C%20WSL-lightgrey">
  <img alt="docs: EN, ZH, JA, KO" src="https://img.shields.io/badge/docs-EN%20%7C%20ZH%20%7C%20JA%20%7C%20KO-orange">
</p>

[English](README.md) | [简体中文](README.zh-CN.md) | [日本語](README.ja.md) | **한국어**

## 왜 필요한가

AI CLI를 두 개 이상 쓰면 어느 머신에서든 같은 세 가지 문제가 생깁니다. 레이아웃을 손으로 짜야 하고, 다른 에이전트가 무엇을 하는지 모르며, 새 머신으로 옮기면 전부 다시 만들어야 합니다. zjt는 이 세 가지만 해결하는 얇은 계층입니다.

의도적으로 심심하게 만들었습니다. 디스패처 하나, 서브커맨드당 파일 하나, 상태는 평문. 데몬도 데이터베이스도 계정도 없습니다.

<p align="center"><img src="docs/architecture.svg" alt="two nodes connected by ssh rpc and a git event repository" width="820"></p>

## zjt의 위치

| | 예시 | 제공하는 것 | 제공하지 않는 것 |
|---|---|---|---|
| 오케스트레이션 프레임워크 | LangGraph, CrewAI, AutoGen | 에이전트 그래프, 메시지 전달, 도구 라우팅 | 기존 CLI가 머신을 넘어 공존할 자리 |
| 에이전트 플랫폼 | Dify, n8n, Flowise | 시각적 흐름, 호스팅 런타임, UI | 그 플랫폼으로부터의 자유 |
| 터미널 에이전트 | Claude Code, Codex, OpenCode, Aider | 저장소 하나에 강한 에이전트 하나 | 에이전트 간·머신 간 협업 |
| **zjt** | 이 저장소 | **기존 CLI**를 위한 레이아웃, 공유 상태, 권고형 임대, 디스패치, 체크포인트 | 에이전트 런타임, 모델 게이트웨이, UI |

그래프 편집기가 필요하면 플랫폼을, 에이전트 하나면 터미널 에이전트를 쓰세요. zjt는 그 사이의 층입니다.

<p align="center"><img src="docs/zjt-demo.gif" alt="zjt demo: a lead dispatches tasks, then the read-only web view" width="820"></p>
<p align="center"><sub>13초: lead가 작업 2개와 실패 1개를 처리하고, 마지막에 읽기 전용 웹 뷰.</sub></p>

## 이것이 아닌 것

- **모델도 프록시도 아닙니다.** zjt는 CLI를 실행·조정할 뿐 모델을 호출하지 않습니다.
- **스케줄러 데몬이 아닙니다.** 상주 서비스도, 데이터베이스도, 큐도 없습니다.
- **강제 잠금이 아닙니다.** 임대는 권고형이며 실제 경계는 워크트리와 파일 권한입니다.

## 기능

- **레이아웃** — 고정 윈도우의 tmux 세션. tmux가 없으면 screen, 둘 다 없으면 헤드리스로 내려갑니다.
- **어댑터** — CLI마다 선언형 파일(`binary`, 단발 실행 인자, 신뢰 수준). 모르는 CLI도 범용 어댑터로 동작합니다.
- **레지스트리** — `start` / `done` / `block` / `note`. 추가 전용 이벤트 로그를 접어 현재 상태를 만듭니다.
- **디스패치** — `agent@node`로 주소 지정. 같은 명령이 로컬에서도 SSH 너머에서도 동일하게 동작합니다.
- **임대** — 범위별 권고형 쓰기 잠금(TTL). 실제 격리는 워크트리와 파일 권한으로 합니다.
- **아웃박스** — 상대에 닿지 않으면 큐에 넣고 5분 → 24시간 지수 백오프로 재시도합니다.
- **체크포인트** — `C-XXXX` 인계 노트. 동기화되는 이벤트 저장소에 보관합니다.
- **리소스 게이트** — PSI 기반 녹/황/적 판정과 cgroup 제한이 붙은 `heavy` 러너.
- **워크트리** — 작업 하나에 작업 트리 하나.
- **JSON 출력** — 모든 목록 명령이 `--json`을 지원하며 `jq`는 필수가 아닙니다.
- **선택적 웹 뷰** — 이벤트 저장소에서 타임라인·작업·임대를 읽기 전용으로 표시. `zjt serve --demo`로 샘플 데이터를 바로 볼 수 있습니다.
- **세션 인벤토리** — 로컬 AI 세션(Claude/Codex/Pi의 JSONL과 OpenCode sqlite)을 읽기 전용으로 목록화·검색(선택, Python 3 필요).

## 요구 사항

| 필수 | 선택(없으면 기능만 저하) |
|---|---|
| bash 3.2+ (macOS 기본 포함), coreutils | `tmux` 또는 `screen`(레이아웃), `git`(동기화), `ssh`(2대 구성), cgroup(리소스 제한) |

root도, 상주 서비스도, 패키지 관리자도 필요 없습니다.

## 설치

```bash
git clone <this-repo> ~/work/zjt
~/work/zjt/scripts/install.sh    # ~/.local/bin에 심볼릭 링크, 설정 예시 생성
zjt init --name "$(hostname)"
zjt doctor
```

**명령 이름과 프로필 사용자 지정**

```bash
./scripts/install.sh --name zs --profile zs   # 명령 이름 zs, 디렉터리 분리
zs init --name mybox
```

별칭은 banner, `--version`, 오류 접두사, 기본 세션 이름을 바꿉니다. 프로필은
설정/상태/데이터를 `~/.config/zs`, `~/.local/state/zs`, `~/.local/share/zs`로 옮깁니다.
피어도 같은 명령 이름을 쓰거나 `ZJT_REMOTE_CMD`를 설정해야 합니다.

다른 체크아웃을 가리키는 `zjt`는 덮어쓰지 않습니다. 정말 바꿀 때만 `--force`를 쓰세요.

Windows는 WSL2를 사용하세요. 네이티브 Windows는 지원하지 않습니다. 자세한 내용은 [이식성 → Windows](docs/ko/PORTABILITY.md#windows)를 보세요. `zjt serve` 바이너리는 Windows에서도 동기화된 저장소를 읽을 수 있습니다.

문제 해결의 유일한 진입점은 `zjt doctor`입니다. bash 버전, 빠진 도구, 디렉터리 권한, 노드 ID, 동기화 저장소 상태, 어댑터 실행 파일, cgroup 지원을 보고합니다.

## 빠른 시작

```bash
zjt                                   # 레이아웃 세션 진입(없으면 생성)
zjt agent start "로그인 개편"           # 무엇을 하는 중인지
zjt lease take repo:app#src/auth      # 쓰기 범위 확보
zjt task new --to claude@laptop --goal "테스트 실행"
zjt task send <task-id>               # 로컬 또는 원격으로 전달
zjt ckpt new "로그인 개편"              # 다음 세션용 체크포인트
zjt gate                              # 무거운 작업을 시작해도 되는지
```

녹화로 보려면: `asciinema play docs/demo.cast`(미리보기: [`docs/demo-preview.svg`](docs/demo-preview.svg)).

## 두 대 구성

```bash
# 양쪽에 설치하고 이름을 붙입니다
zjt init --name laptop
zjt init --name server

# 각자의 node.conf
#   peer.server = user@host
#   peer.laptop = user@host

zjt sync init --local        # 또는: zjt sync init <git-remote-url>
zjt sync push
```

상태 교환은 git입니다. 공유되는 것은 이벤트 로그뿐이고 각 노드는 자기 디렉터리에만 쓰므로 `pull --rebase`가 충돌하지 않습니다. 동기 작업(임대, 디스패치, 상태 조회)은 SSH 위의 `k=v` 라인 프로토콜을 씁니다.

상대 키가 셸을 얻지 못하도록 제한합니다.

```
command="zjt rpc serve",no-pty,no-agent-forwarding ssh-ed25519 AAAA... zjt
```

## 명령

| 명령 | 용도 |
|---|---|
| `zjt init` | 노드 초기화 또는 번들 가져오기 |
| `zjt export` | 자격 증명 없는 이전 번들 내보내기 |
| `zjt doctor` | 플랫폼·설정 점검(`--json`) |
| `zjt layout` | 레이아웃: `enter` `repair` `list` `status` `kill` |
| `zjt adapter` | 어댑터: `list` `show` `detect` `run` |
| `zjt agent` | 레지스트리: `start` `done` `block` `note` `status` |
| `zjt task` | 작업: `new` `list` `show` `send` `wait` `done` |
| `zjt lease` | 쓰기 임대: `take` `free` `status` `break` |
| `zjt outbox` | 전송 대기: `list` `add` `flush` `drop` |
| `zjt ckpt` | 체크포인트: `new` `list` `show` `done` `lint` |
| `zjt rpc` | 머신 간 호출: `serve` `call` |
| `zjt sync` | 이벤트 저장소: `init` `status` `pull` `push` |
| `zjt peer` | 피어: `add` `list`(도달성 확인) `remove` |
| `zjt wt` | 워크트리: `new` `ls` `path` `rm` |
| `zjt gate` | 리소스 판정(`--json` / `--quiet`) |
| `zjt heavy` | 제한 하에서 무거운 명령 실행 |
| `zjt digest` | 읽기 전용 세션 목록·검색(Python 3 필요) |

종료 코드: `0` 성공, `2` 인자 오류, `3` 임대 또는 적색 게이트로 거부, `4` 상대에 도달 불가.

## 디렉터리

| 용도 | 기본값 | 동기화 |
|---|---|---|
| 설정 | `${XDG_CONFIG_HOME:-~/.config}/zjt` | `zjt export`로 이전 |
| 상태 | `${XDG_STATE_HOME:-~/.local/state}/zjt` | 안 함 |
| 데이터 | `${XDG_DATA_HOME:-~/.local/share}/zjt` | git(`sync/`) |

셋 다 `ZJT_CONFIG_DIR` / `ZJT_STATE_DIR` / `ZJT_DATA_DIR`로 덮어쓸 수 있습니다.

## JSON 출력

```bash
zjt agent status --json
zjt task list --json
zjt outbox list --json
zjt sync status --json
zjt gate --json
```

출력은 순수 JSON입니다. 생성에 `jq`나 Python이 필요하지 않습니다.

## 문서

- [아키텍처](docs/ko/ARCH.md) · [English](docs/ARCH.md) · [简体中文](docs/zh-CN/ARCH.md) · [日本語](docs/ja/ARCH.md)
- [범위](docs/ko/SCOPE.md) · [English](docs/SCOPE.md) · [简体中文](docs/zh-CN/SCOPE.md) · [日本語](docs/ja/SCOPE.md)
- [계약](docs/ko/CONTRACTS.md) · [English](docs/CONTRACTS.md) · [简体中文](docs/zh-CN/CONTRACTS.md) · [日本語](docs/ja/CONTRACTS.md)
- [이식성](docs/ko/PORTABILITY.md) · [English](docs/PORTABILITY.md) · [简体中文](docs/zh-CN/PORTABILITY.md) · [日本語](docs/ja/PORTABILITY.md)
- [로드맵](docs/ROADMAP.md)(영어) · [확장](docs/EXTENSIONS.md)(영어) · [MCP/A2A 상호운용](docs/INTEROP.md)(영어) · [호환성](docs/COMPATIBILITY.md)(영어) · [Gitea 사용법](docs/GITEA.md)(영어) · [에이전트 오케스트레이션](docs/ORCHESTRATION.md)(영어)

## 기여

[CONTRIBUTING.ko.md](CONTRIBUTING.ko.md)를 보세요([English](CONTRIBUTING.md) · [简体中文](CONTRIBUTING.zh-CN.md) · [日本語](CONTRIBUTING.ja.md)). 보안: [SECURITY.md](SECURITY.md). 커뮤니티 규범: [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md). 논의와 피드백은 [LINUX DO](https://linux.do/) 커뮤니티에서도 진행합니다.

## 라이선스

[MIT](LICENSE)