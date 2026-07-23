# mhai-work-agy — 근무 하네스 플러그인 (Antigravity CLI)

`startwork`(출근) → goal 루프 → `leave`(퇴근) 사이클을 제공한다.
스킬과 달리 컨텍스트 수집·기록 검증·루프 지속을 셸 스크립트와 훅이 결정론적으로 수행한다.

> 이 플러그인은 [Loop Engineering](https://www.developing.dev/p/loop-engineering) 글의 6가지 핵심 부품을 Antigravity CLI 환경에서 완전 구현한 것이다.

## 구성

```
mhai-work/
├── plugin.json                  # 플러그인 매니페스트 (Antigravity 형식)
├── hooks.json                   # SessionStart(goal 상태 주입) + Stop(goal 루프 지속) 훅
├── mcp_config.json              # MCP 서버 연동 템플릿 (Connectors — Linear, GitHub, Slack)
├── agents/
│   └── goal-verifier.md         # goal 완료 판정자 — 구현과 분리된 읽기 전용 서브에이전트
├── skills/
│   ├── startwork/
│   │   └── SKILL.md             # 출근 스킬 — 수집·보고·승인·goal 루프 개시
│   ├── leave/
│   │   └── SKILL.md             # 퇴근 스킬 — 기록·검증·보고
│   └── work-conventions/
│       └── SKILL.md             # goals.md·worklog.md 형식 명세 + 루프 규칙
├── rules/
│   └── loop-rules.md            # 전역 루프 규칙 (역할 분리, 격리, 모델 티어링)
└── scripts/
    ├── collect-startwork.sh     # 출근 시 맥락 수집 스크립트
    ├── collect-leave.sh         # 퇴근 시 맥락 수집 + 루프 해제 스크립트
    ├── verify-leave.sh          # 퇴근 기록 검증 스크립트 (worklog/goals 검증)
    ├── goal-status.sh           # SessionStart용 goal 상태 요약 출력
    ├── loop-start.sh            # 승인된 goal 등록 → .mhai-work/on-duty 생성 (루프 시작)
    └── check-goal-loop.sh       # Stop 훅 — goal 미완료 시 세션 정지 차단 (exit 2)
```

## goal 루프 동작 (핵심)

1. `startwork` 스킬 2단계에서 사용자가 오늘 작업을 승인하면 `loop-start.sh G-1 G-3 ...`이 `.mhai-work/on-duty`에 승인 goal ID를 기록한다.
2. 이후 모델이 응답을 끝내려 할 때마다 **Stop 훅**(`check-goal-loop.sh`)이 goals.md에서 승인 goal의 `- 상태:` 줄을 읽어, 전부 `완료|중단|보류`가 아니면 정지를 차단하고 남은 goal을 피드백한다 → 모델이 작업을 계속한다 (루프 강제).
3. `완료` 처리는 `goal-verifier` 서브에이전트의 판정 `통과` 후에만 허용된다 (만든 쪽 ≠ 판정하는 쪽).
4. 탈출 경로: 전 goal 완료 / 블로커 goal `상태: 중단` 기록 / `leave` 스킬 진입(차단 해제) / 당일이 아닌 잔류 상태(자동 청소) / 미완 goal 절의 변경 없이 연속 10회 차단(무진전 — 무한 루프 방지. 해당 goal의 상태·진행 메모 갱신 시 카운터 리셋).
5. 세션이 끊겨도 `.mhai-work/on-duty`와 goals.md 진행 메모가 남아, SessionStart 훅이 다음 세션에 루프 이어받기를 지시한다.

## 루프 엔지니어링 6부품 매핑

| 부품 | 글의 설명 | 이 플러그인의 구현 |
|---|---|---|
| **Automations**(자동 실행) | 일정에 따른 발견·분류 자동 실행 | Stop 훅이 goal 달성까지 루프를 자동 지속. SessionStart 훅이 매 세션 goal 상태 주입. 아래 '자동 실행' 절 참고 |
| **Worktrees**(작업 격리) | 병렬 에이전트 파일 충돌 방지 | 병렬 구현 서브에이전트에 `Workspace: "branch"` 지정 규칙 (startwork 3단계) |
| **Skills**(맥락 문서화) | 프로젝트 지식을 코드화 | `skills/work-conventions` — 문서 형식·루프 규칙을 스크립트와 공유하는 계약으로 문서화 |
| **Plugins & Connectors**(외부 연동) | 외부 도구 연동 (MCP) | 이 플러그인 자체 + `mcp_config.json`(Linear·GitHub·Slack MCP 서버 연동 템플릿) |
| **Sub-agents**(역할 분리) | 만든 쪽 ≠ 검증하는 쪽 | `agents/goal-verifier`(모델 판정) + `verify-leave.sh`(기계 검증) — 구현자 자가 채점 금지 |
| **Memory**(외부 기억) | 세션 간 디스크 기반 상태 | goals.md·worklog.md·`.mhai-work/on-duty` — SessionStart 훅이 매 세션 주입·인계 |

## 자동 실행 (아침 트리아지)

매일 아침 출근 보고까지 자동으로 준비하려면:

- **Antigravity Scheduled Tasks**: `agy` 세션에서 `/schedule`로 "매일 09:00에 startwork 스킬 실행" 루틴을 등록한다. 세션이 열려 컨텍스트 수집·goal 동기화·출근 보고까지 자동 수행되고, 2단계 승인 지점에서 사람의 승인을 기다린다 (승인 전 코드 수정 없음 — 이해 빚 방어선).
- **OS 스케줄러**: Windows 작업 스케줄러에서 `agy` 명령과 함께 startwork 스킬을 실행하면 출근 보고 생성까지 수행된다.
- **GitHub Actions**: CI/CD에서 cron 트리거로 일일 트리아지를 실행할 수 있다.

관리 대상 문서(사용 프로젝트 기준 상대 경로): `docs/context/goals.md`(goal — roadmap 파생), `docs/context/worklog.md`(근무 일지).

## 설치

### 전역 설치 (모든 프로젝트에서 사용)

```bash
# 플러그인 디렉토리를 전역 경로에 복사 또는 심볼릭 링크/정션
cp -r D:\AntigravityWorkSpace\mhai-work-agy ~/.gemini/antigravity-cli/plugins/mhai-work-agy
# 또는 (Windows)
cmd /c mklink /J "%USERPROFILE%\.gemini\antigravity-cli\plugins\mhai-work-agy" "D:\AntigravityWorkSpace\mhai-work-agy"
```

### 프로젝트별 설치 (특정 프로젝트에서만 사용)

```bash
# 프로젝트 루트의 .agents/plugins/ 디렉토리에 복사 또는 심볼릭 링크
cp -r D:\AntigravityWorkSpace\mhai-work-agy <프로젝트 루트>/.agents/plugins/mhai-work-agy
```

설치 후 Antigravity CLI를 재시작하면 `startwork`, `leave` 스킬과 SessionStart/Stop 훅이 활성화된다.
`/skills` 명령으로 스킬 목록을 확인하고, `/hooks` 명령으로 훅 등록을 확인한다.

## Claude Code 플러그인과의 차이

| 항목 | Claude Code 원본 | Antigravity CLI 버전 |
|---|---|---|
| 매니페스트 위치 | `.claude-plugin/plugin.json` | 루트 `plugin.json` |
| 훅 위치 | `hooks/hooks.json` | 루트 `hooks.json` |
| 슬래시 커맨드 | `commands/*.md` | `skills/*/SKILL.md` (스킬로 변환) |
| 규칙 파일 | `AGENTS.md` 인라인 | `rules/loop-rules.md` |
| 외부 연동 | MCP 서버 (별도 설정) | `mcp_config.json` (플러그인 내장 템플릿) |
| 스크립트 경로 변수 | `${CLAUDE_PLUGIN_ROOT}` | `${PLUGIN_ROOT}` |
| 모델 이름 | opus / sonnet / haiku | pro / inherit / flash |
| 서브에이전트 격리 | `isolation: "worktree"` | `Workspace: "branch"` |
| 서브에이전트 도구 | `Bash, Read, Glob, Grep` | `read_file, view_file, grep_search, list_dir, run_command` |

## 동작 원리 (스킬 대비 개선점)

| 단계 | 스킬만 사용 | 이 플러그인 |
|---|---|---|
| 컨텍스트 수집 | 모델이 지시를 따라 직접 읽음 (누락 위험) | 스킬 진입 시 스크립트가 결정론적으로 수집 |
| 퇴근 기록 | 모델이 형식을 지켰다고 자가 판단 | `verify-leave.sh`가 날짜·기준 커밋·필수 항목을 기계 검증 |
| goal 인지 | startwork 때만 | SessionStart 훅이 모든 세션에 goal 상태 주입 |
| 루프 지속 | 모델이 지시문을 따르길 기대 (중도 정지 가능) | Stop 훅이 승인 goal 완료·중단 전 정지를 기계적으로 차단 |
| 완료 판정 | 구현한 모델이 자가 판정 | goal-verifier 서브에이전트(분리된 컨텍스트)가 증거 기반 판정 |
