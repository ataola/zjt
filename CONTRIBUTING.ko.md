# zjt에 기여하기

시간을 내 주셔서 감사합니다. 이 프로젝트는 한 사람이 유지하며 매일 사용합니다. 작고 집중된 변경이 가장 빨리 리뷰됩니다.

[English](CONTRIBUTING.md) | [简体中文](CONTRIBUTING.zh-CN.md) | [日本語](CONTRIBUTING.ja.md) | **한국어**

## 시작하기 전에

- **버그**: 버그 템플릿으로 issue를 열고 `zjt doctor` 출력을 붙여 주세요.
- **새 기능**: 먼저 feature request를 열어 주세요. 범위는 의도적으로 작으며, 코어에 들어갈지는 [docs/SCOPE.md](docs/SCOPE.md)의 세 가지 기준으로 판단합니다.
- **보안**: 공개 issue를 만들지 말고 [SECURITY.md](SECURITY.md)에 따라 비공개로 보고해 주세요.
- **질문**: question 템플릿을 사용해 주세요.

## 개발 환경

```bash
git clone <this-repo> ~/work/zjt
cd ~/work/zjt
./scripts/install.sh      # 선택: zjt를 ~/.local/bin에 링크
bash tests/run.sh         # 모두 임시 HOME에서 실행
```

테스트는 실제 설정이나 tmux 세션을 건드리지 않습니다. `ZJT_CONFIG_DIR`, `ZJT_STATE_DIR`, `ZJT_DATA_DIR`, `ZJT_SESSION`은 임시 디렉터리로 바뀝니다.

## 지켜야 할 것

1. **런타임 의존성을 늘리지 않습니다.** bash 3.2 + coreutils가 상한입니다. `mapfile`, 연관 배열, `${var,,}`는 macOS 기본 bash를 깨뜨리므로 쓰지 않습니다.
2. **서브커맨드 하나에 파일 하나.** 새 명령은 `libexec/zjt-<name>`에 두고 `bin/zjt` usage에 등록합니다. `bin/zjt`는 300줄 미만으로 유지합니다.
3. **설정과 상태를 분리합니다.** 설정은 사람이 쓰고(`key = value`), 상태는 기계가 씁니다. 상태는 git에 넣지 않습니다.
4. **저장소에 비밀을 두지 않습니다.** 어댑터는 환경 변수 이름만 적고 값은 적지 않습니다.
5. **지루함이 영리함을 이깁니다.** 데몬, 데이터베이스, 상주 서비스가 필요한 안은 코어가 아니라 확장 디렉터리에 속합니다.

## 코드 스타일

- Shell: 2칸 들여쓰기, `set -uo pipefail`, 함수 변수는 `local`, 모든 확장은 인용.
- JSON 파서를 추가하기 전에 `awk`/`sed`로 충분한지 먼저 생각합니다.
- 사용자 메시지는 짧고 명령형이며, 한계를 정직하게 적습니다.
- 새 서브커맨드에는 usage 헤더 주석, `-h`/`--help`, `README.md` 항목이 필요합니다.

## 테스트

테스트가 계약입니다. 다음 두 가지가 모두 통과해야 합니다.

```bash
bash -n bin/zjt lib/zjt_lib.sh libexec/* scripts/*.sh tests/*.sh
bash tests/run.sh
```

새 동작에는 `tests/run.sh`에 단언을 추가합니다. 테스트는 네트워크, 시각, 호스트 부하에 의존하면 안 됩니다.

## 커밋

- 커밋 하나에 주제 하나. 무관한 리팩터링을 섞지 않습니다.
- 메시지: `type: 무엇을 왜 바꿨는지` (type: `feat` `fix` `docs` `chore` `ci` `test`).
- 사용자에게 보이는 변경은 `CHANGELOG.md`의 `Unreleased`에 한 줄 추가합니다.
- 문서를 건드리면 가능한 범위에서 번역도 갱신합니다. 어려우면 PR에 적어 두면 됩니다.

## Pull Request

템플릿을 채워 주세요. 좋은 PR은:

- 수정보다 문제를 먼저 설명합니다.
- 실제로 실행한 명령과 결과를 적습니다.
- 동작이 바뀌면 `README.md`, `docs/`, `CHANGELOG.md`를 갱신합니다.
- 한 번에 리뷰할 수 있는 크기로 유지합니다.

AI 에이전트가 작성했다면 PR에 밝혀 주세요. 책임은 제출자에게 있습니다.

## 릴리스

메인테이너가 `main`에 `vX.Y.Z` 태그를 달면 CI가 커밋 메시지로 릴리스 노트를 만듭니다. **이미 푸시한 태그는 옮기지 않습니다**. 패치 릴리스를 냅니다.

## 번역

번역은 영어 파일 옆에 둡니다.

- `README.md` → `README.zh-CN.md`, `README.ja.md`, `README.ko.md`
- `CONTRIBUTING.md` → `CONTRIBUTING.zh-CN.md`, `CONTRIBUTING.ja.md`, `CONTRIBUTING.ko.md`
- `docs/*.md` → `docs/{zh-CN,ja,ko}/*.md`

영어가 유일한 기준입니다. 영어가 바뀌면 가능하면 같은 PR에서 번역도 갱신하고, 어려우면 `documentation` 라벨의 후속 issue를 열어 주세요.