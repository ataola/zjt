# 아키텍처

> 한 문장: **얇은 디스패처 + 서브커맨드당 파일 하나 + 추가 전용 이벤트 로그**. 데몬도, 데이터베이스도, 필수 네트워크도 없습니다.

[English](../ARCH.md) | [简体中文](../zh-CN/ARCH.md) | [日本語](../ja/ARCH.md) | **한국어**

## 계층

```
bin/zjt            진입점: 자기 위치 탐색, 디렉터리 결정, 디스패치
libexec/zjt-*      서브커맨드: 파일 하나에 일 하나
lib/zjt_lib.sh     공용 함수: 설정, 이벤트, 레지스트리
adapters/*.conf    AI CLI의 선언형 기술
```

`bin/zjt`는 디스패치만 합니다. 서브커맨드 추가는 `libexec/zjt-<name>` 추가이며 진입점은 바뀌지 않습니다. 사설·서드파티 명령은 `ZJT_EXTRA_PATH`(기본 `~/.config/zjt/libexec`)에 두며, 번들 `libexec/` 다음에 검색되므로 확장이 코어를 덮어쓸 수 없습니다.

## 세 디렉터리, 세 가지 수명

| 디렉터리 | 내용 | 작성자 | 머신 간 |
|---|---|---|---|
| `$ZJT_CONFIG_DIR` | `node.conf`, `layout.conf`, `adapters/` | 사람 | `zjt export`로 이동 |
| `$ZJT_STATE_DIR` | `leases/`, `run/`(`outbox/` 포함) | 기계 | **안 함** |
| `$ZJT_DATA_DIR/sync` | `events/`, `tasks/`, `checkpoints/` | 기계 | git |

설정이 없어도 오류가 아닙니다. 레이아웃은 저장소의 `config/layout.example.conf`로 대체됩니다. 이것이 "clone해서 새 머신에서 바로 실행"의 전제입니다.

## 노드 ID

- `zjt init`이 무작위 ID(날짜 + 8바이트)를 만듭니다. 호스트 이름에서 유도하지 않습니다.
- 디스크 복제나 설정 복사는 같은 ID를 가져옵니다. `zjt doctor`가 `node.conf`에 ID가 하나뿐인지 확인합니다.
- `zjt init --import`는 항상 ID를 다시 만듭니다. 번들에는 레이아웃, 어댑터, 상대만 들어갑니다.

## 이벤트 로그

각 노드는 `events/<자기 ID>/<YYYY-MM>.tsv`에만 쓰며 7개 열이 고정입니다.

```
ts  kind  agent  parent  task  scope  note
```

- 두 머신이 같은 파일에 쓰지 않으므로 git 병합이 충돌하지 않고 `pull --rebase`가 안전합니다.
- 레지스트리는 fold입니다. 시간순으로 정렬해 `agent`별 마지막 `kind`를 취합니다.
- 추가만 하고 이전 줄은 고치지 않습니다. 증가는 월 단위 파일로 억제합니다.

왜 JSONL이 아니라 TSV인가: bash 3.2에는 JSON 파서가 없고 v0.1은 `jq`나 Python 의존을 거부했습니다. 필드는 고정이고 값에 탭과 개행을 허용하지 않으므로 `awk -F'\t'`로 접을 수 있습니다. JSON은 **출력** 형식(`--json`)일 뿐 저장 형식이 아닙니다.

## 임대(권고형)

- `$ZJT_STATE_DIR/leases/<slug>.lease`에 `scope`, `holder`, `taken`, `expiry`를 저장합니다.
- 보장하는 것은 "합의상 동시에 쓰지 않는다"뿐입니다. 에이전트는 무시하고 쓸 수 있습니다. **실제 강제는 `zjt wt`와 파일 권한뿐입니다.**
- 기본 TTL은 900초이며 만료된 임대는 가져갈 수 있습니다. `zjt lease break`는 사람의 해제 수단입니다.
- 스코프의 권위는 임대 파일을 가진 머신입니다. 분산 합의는 없습니다.

## 머신 간

- 동기 작업은 `zjt rpc`: SSH stdin/stdout 위의 `k=v` 라인 프로토콜.
- 비동기 상태는 `zjt sync`: git 이벤트 저장소.
- 데몬, HTTP, 메시지 큐가 없습니다. 상대에 닿지 않으면 작업은 `queued`로 남고 재시도 폭주가 없습니다.

## 실패와 백오프(v0.2)

- 도달 불가면 작업을 `$ZJT_STATE_DIR/run/outbox/`에 넣습니다.
- `zjt outbox flush`가 5분 → 15분 → 45분 → 2시간 → 6시간 → 12시간 → 24시간으로 재시도합니다. `--force`는 백오프를 무시합니다.
- 백오프 상태는 로컬 전용이라 다른 머신이 "몇 번 재시도했는지"를 이어받지 않습니다.

## 리소스 게이트(v0.2)

- `zjt gate`는 PSI `avg10`만 봅니다. io 20/50, cpu 30/80, memory 20/60(황/적).
- 적색은 exit 3. PSI가 없는 플랫폼(macOS)은 판정하지 않고 설명과 함께 통과시킵니다.
- `zjt heavy`는 게이트를 통과한 뒤 `MemoryMax` / `CPUQuota` / `nice` / `ionice`를 적용합니다. systemd가 없으면 `nice`만 씁니다.

## 복잡성 차단

- 플러그인 런타임이 없습니다. 확장은 이름이 맞는 실행 파일입니다.
- 설정 언어가 없습니다. `key = value`, `#` 주석.
- 버전 있는 상태 마이그레이션이 없습니다. v0.1 디렉터리가 최종이며 필드는 추가만 하고 이름을 바꾸지 않습니다.

최종 확인: 2026-12-09, `libexec/`와 `lib/zjt_lib.sh` 실측과 일치.