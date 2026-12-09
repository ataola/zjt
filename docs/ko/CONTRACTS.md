# 계약

> 바꾸기 전에 합의해야 하는 것들입니다.

[English](../CONTRACTS.md) | [简体中文](../zh-CN/CONTRACTS.md) | [日本語](../ja/CONTRACTS.md) | **한국어**

## 1. 서브커맨드 = 실행 파일

- `zjt xxx`는 `libexec/zjt-xxx`로 디스패치하고, 없으면 `ZJT_EXTRA_PATH`를 찾습니다.
- 짧은/긴 플래그는 동등: `zjt -h` / `zjt --help`. 새 서브커맨드는 `usage()`와 `README.md` 양쪽에 등록합니다.
- 종료 코드: `0` 성공, `2` 인자 오류, `3` 임대 또는 적색 게이트 거부, `4` 상대 도달 불가, `124` 타임아웃(`task wait`). 나머지는 서브커맨드 정의입니다.

## 2. 설정은 `key = value`

- 한 줄에 `key = value` 하나, `#`은 주석, 점이 있는 키는 계층(`window.1.name`, `peer.mac`).
- YAML/TOML/JSON은 쓰지 않습니다. bash 3.2에 파서가 없고 의존성이 하나 늘 때마다 깨질 길이 늘어납니다.
- 빈 값은 유효합니다(`command =`는 명령 없음).

## 3. 세 디렉터리를 섞지 않기

| 변수 | 기본값 | 규칙 |
|---|---|---|
| `ZJT_CONFIG_DIR` | `~/.config/zjt` | 사람이 편집. `zjt export`로 이동 |
| `ZJT_STATE_DIR` | `~/.local/state/zjt` | 머신 로컬. 지우면 기본값. git에 넣지 않음(`leases/`, `run/outbox/`) |
| `ZJT_DATA_DIR` | `~/.local/share/zjt` | 이벤트 저장소만(`sync/`, `events/ tasks/ checkpoints/`) |

쓰기를 하는 서브커맨드는 어디에 쓰는지 먼저 판단합니다. 설정을 상태 디렉터리에 두지 않고 실행 데이터를 설정 디렉터리에 두지 않습니다.

## 4. 이벤트 형식 동결

```
ts \t kind \t agent \t parent \t task \t scope \t note
```

- `ts`는 UTC ISO 8601, `kind`는 아래 표, 빈 필드도 자리를 차지합니다.
- 값에 탭과 개행 금지. `zjt_event`가 공백으로 바꿉니다.
- 새 `kind` 추가는 가능, 열 순서 변경은 불가.

| kind | 의미 |
|---|---|
| `start` / `done` / `block` / `note` | 에이전트 상태 |
| `task.new` / `task.run` / `task.done` / `task.failed` / `task.queued` | 작업 수명 주기 |

## 5. 어댑터

```ini
name = claude
binary = claude
detect = claude --version
oneshot.args = -p {prompt}
result.capture = stdout
env_pass = ANTHROPIC_API_KEY
trust = elevated
```

- `oneshot.args`는 공백으로 나뉘며 **`{prompt}`는 반드시 독립 인자**여야 합니다(문자열에 넣으면 공백 포함 대상이 깨집니다).
- `env_pass`는 안내용일 뿐입니다. zjt는 값을 저장하지도 읽지도 않습니다.
- `trust`: `untrusted`(공개 내용만) / `standard` / `elevated`(내부망과 자격 증명 접촉 가능).

## 6. RPC 프로토콜

요청과 응답은 `k=v` 줄입니다. 요청은 `op=`로 시작하고 응답은 `ok=1` 또는 `ok=0`으로 시작합니다.

| op | 입력 | 비고 |
|---|---|---|
| `ping` | — | 생존 확인 |
| `capabilities` | — | 노드 이름, proto, OS, mux, cgroup |
| `status` | — | 상대 레지스트리 |
| `lease.take` | `scope` `holder` `ttl` | 거부는 `ok=0` |
| `lease.free` | `scope` `holder` | |
| `task.dispatch` | `id` `to` `scope` `goal` `acceptance` | 저장 후 실행 |

## 7. 버전과 호환성

- 버전은 `bin/zjt`의 `ZJT_VERSION`에만 있습니다. 릴리스는 `v*` 태그.
- `proto=1`은 안정적입니다. op 추가는 호환, 삭제나 의미 변경은 proto를 올립니다.
- 디렉터리 구조, 이벤트 열, 설정 키는 공개 계약입니다. 바꾸기 전에 issue를 여세요.

## 8. 아웃박스와 체크포인트

- 아웃박스는 `$ZJT_STATE_DIR/run/outbox/<task-id>`, 키는 `task` `peer` `attempts` `next_at`.
  백오프는 고정: 5분 → 15분 → 45분 → 2시간 → 6시간 → 12시간 → 24시간. `next_at`은 epoch 초.
- 큐는 **동기화하지 않습니다**. 다른 머신이 재시도 횟수를 이어받지 않습니다. 작업 본체는 동기화되어 보입니다.
- 체크포인트는 `$ZJT_DATA_DIR/sync/checkpoints/<C-XXXX>.md`에 있고 `zjt sync`로 이동합니다.
  ID는 `C-` + 무작위 2바이트(대문자). 본문 예산은 60줄이며 초과하면 `zjt ckpt lint`가 실패합니다.

## 9. 리소스 게이트

- `zjt gate`는 PSI `avg10`만 봅니다. 임계값은 `config/gate.conf` 키(자원별 황/적).
- 적색은 `exit 3`. PSI가 없는 플랫폼은 판정하지 않고 실패하지도 않습니다.
- `zjt heavy`는 systemd 없이도 동작해야 합니다: systemd-run scope → nice + ionice → nice.

## 10. JSON 출력

- `--json`은 stdout에 JSON 값 하나만 출력합니다.
- 생성에 `jq`나 Python이 필요 없습니다. 숫자는 숫자로, 없는 값은 `null`.
- JSON은 출력 전용이고 디스크에는 `key = value`와 TSV가 남습니다.

## 11. 커밋 규칙

- 커밋 하나에 주제 하나. `CHANGELOG.md`에 "왜"를 적습니다.
- shell을 바꾸면 `bash -n`과 `tests/run.sh`. 둘 다 통과한 뒤 커밋합니다.
- 자격 증명, 내부 주소, 개인 경로를 저장소에 넣지 않습니다.

최종 확인: 2026-12-09.