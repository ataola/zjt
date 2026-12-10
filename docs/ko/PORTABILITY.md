# 이식성

> 목표: Linux / macOS / NAS에서 "clone → init → doctor → 사용 가능". root도, 같은 사용자 이름도 필요 없습니다.

[English](../PORTABILITY.md) | [简体中文](../zh-CN/PORTABILITY.md) | [日本語](../ja/PORTABILITY.md) | **한국어**

## 플랫폼 지원

| 플랫폼 | CLI 본체 | `zjt serve` | 상태 |
|---|---|---|---|
| Linux x86_64 | 지원 | 지원 | 주력, CI 있음 |
| Linux arm64 | 지원 | 지원 | 본체는 ARM 미검증 |
| NAS(Linux) | 지원 | 지원 | 문서 있음, tmux 없는 경우 많음 |
| macOS Intel / Apple Silicon | 지원 | 지원 | bash 3.2 기준 구현, **CI 없음** |
| Windows WSL2 | 지원 | 지원 | 권장 경로 |
| Windows 네이티브 | 미지원 | 바이너리만 | WSL 사용 |
| FreeBSD / Termux 등 | 미확인 | 직접 빌드 | 커뮤니티 |
| 컨테이너(Linux) | 지원 | 지원 | 검증됨 |

Windows는 WSL2를 사용하세요. 네이티브 `cmd`/PowerShell은 지원하지 않습니다.
`zjt serve` 바이너리는 Windows에서도 동기화된 저장소를 읽을 수 있습니다.

## 필수 요건

| 항목 | 요건 | 없을 때 |
|---|---|---|
| bash | 3.2+ | 진입점이 뜨지 않음(연관 배열, `mapfile` 미사용) |
| coreutils | `date` `od` `tar` `awk` `tr` `find` | 이벤트와 설정 입출력이 깨짐 |
| 쓰기 가능한 디렉터리 | 세 개의 `ZJT_*_DIR` | `doctor`가 실패를 보고 |

## 선택 기능

| 기능 | 없을 때 |
|---|---|
| `tmux` | screen이 있으면 screen 사용. 없으면 레이아웃 세션 없음 |
| `screen` | 헤드리스로 전환. `agent` / `task` / `lease` / `rpc`는 동작 |
| `git` | 단일 머신만. `sync` 불가 |
| `ssh` | 단일 머신만. `peer.*`와 원격 `task send` 불가 |
| cgroup | `doctor` 경고. 리소스 제한 없음 |
| `python3` | `zjt digest` 사용 불가. 나머지 명령은 정상 |

## 플랫폼별

### Linux

- 표준 경로로 동작합니다. NAS에서는 `ZJT_STATE_DIR`, `ZJT_DATA_DIR`을 데이터 볼륨으로 지정하세요.
- 선택: systemd user timer로 `zjt sync pull`.

### macOS

- 기본 bash는 3.2입니다. `mapfile`, 연관 배열, `${var,,}`는 **쓸 수 없습니다**(`tests/run.sh`가 잡습니다).
- `readlink -f`가 없습니다. `bin/zjt`는 루프로 심볼릭 링크를 해석합니다.
- `date -u +%Y-%m-%dT%H:%M:%SZ`는 동작합니다. GNU 전용 플래그는 쓰지 마세요.

### NAS(Synology / TrueNAS / OMV)

- SSH가 기본 비활성일 수 있습니다. 켠 뒤 비대화형 셸의 `PATH`에 `zjt`가 있는지 확인하세요. 가장 안전한 방법은 `node.conf`에 절대 경로를 적거나 상대에 `command="/usr/local/bin/zjt rpc serve"`를 지정하는 것입니다.
- 홈 디렉터리가 영속적이지 않을 수 있습니다. `ZJT_STATE_DIR`, `ZJT_DATA_DIR`을 볼륨으로 지정하세요.
- tmux가 보통 없고, 레이아웃 세션이 없는 것은 정상입니다.
- 기본 작업 스케줄러로 `zjt sync pull && zjt sync push`를 실행하세요. cron 외에는 설치하지 않습니다.

## 새 머신으로 이전(3단계)

```bash
# 이전 머신
zjt export -o /tmp/zjt-node.tar.gz

# 새 머신
zjt init --import /tmp/zjt-node.tar.gz --name newbox
zjt doctor
```

- 번들에는 `node.conf`, `layout.conf`, `adapters/`만 들어가며 **자격 증명은 없습니다**.
- 가져오기 시 노드 ID를 다시 만들고, `doctor`가 ID가 하나인지 확인합니다.
- 새 환경에 맞게 상대 주소를 고칩니다: `peer.<name> = <ssh target>`.

## 두 대 인수 확인

```bash
printf 'op=ping\n'         | zjt rpc call server
printf 'op=capabilities\n' | zjt rpc call server
zjt task new --to echo@server --goal "hello"
zjt task send <task-id>          # 완료되어야 함
```

상대가 오프라인이면 `task send`는 `4`를 반환하고 작업은 `queued`로 남으며 아웃박스에 들어갑니다. 재시도 폭주는 없습니다.

## 자동화

선택 타이머로 아웃박스와 이벤트 저장소를 데몬 없이 움직일 수 있습니다.

**systemd(Linux)**

```bash
mkdir -p ~/.config/systemd/user
cp config/systemd/zjt-*.service config/systemd/zjt-*.timer ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now zjt-outbox.timer zjt-sync.timer
systemctl --user list-timers 'zjt-*'
```

**launchd(macOS)**

```bash
cp config/launchd/com.zjt.tick.plist ~/Library/LaunchAgents/
launchctl load ~/Library/LaunchAgents/com.zjt.tick.plist
```

**NAS / cron**

```cron
*/15 * * * * $HOME/.local/bin/zjt outbox flush
*/10 * * * * $HOME/.local/bin/zjt sync pull && $HOME/.local/bin/zjt sync push
```

할 일이 없으면 타이머는 아무것도 하지 않습니다. 원격이 없으면 `sync pull` / `sync push`는 조용히 건너뜁니다.

## 패키징

- 소스 tarball과 `scripts/install.sh`. npm 패키지도, 패키지 관리자 의존도 없습니다.
- 컨테이너 이미지는 NAS 편의용이며 주 경로가 아닙니다.
- Homebrew tap은 계획 중입니다.

**컨테이너(NAS 또는 Docker 호스트)**

```bash
docker build -t zjt:latest .
docker run --rm -it \
  -v "$PWD/zjt-data:/data" \
  -v "$HOME/.ssh:/root/.ssh:ro" \
  zjt:latest
```

이미지에는 bash, git, ssh, tmux, screen, jq, python3가 들어 있고
`ZJT_CONFIG_DIR=/data/config`, `ZJT_STATE_DIR=/data/state`,
`ZJT_DATA_DIR=/data/data`가 설정되어 있어 볼륨 하나에 셋을 담습니다.
`docker-compose.example.yml`을 참고하세요.

최종 확인: 2026-12-09.