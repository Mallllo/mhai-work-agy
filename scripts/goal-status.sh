#!/bin/sh
# SessionStart 훅 — 모든 세션 시작 시 goal 상태 1줄 요약을 컨텍스트로 주입
cd "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || exit 0
GOALS=docs/context/goals.md
[ -f "$GOALS" ] || exit 0

echo "[mhai-work] 현재 goal 상태 (상세: docs/context/goals.md):"
grep '^## ' "$GOALS" | sed 's/^## //'

# 근무 중 세션이 끊겼다 재개된 경우 — 루프 상태를 인계 (외부 기억)
if [ -f .mhai-work/on-duty ] && [ "$(head -1 .mhai-work/on-duty 2>/dev/null)" = "date: $(date +%F)" ]; then
  echo "[mhai-work] 근무 중(on-duty) — 승인된 goal:$(grep -v '^date:' .mhai-work/on-duty | tr '\n' ' ' | sed 's/ *$//')"
  echo "[mhai-work] 이 세션은 진행 중이던 goal 루프를 이어받아 계속 진행할 것 (재승인 불필요, goals.md의 진행 메모 참조)"
fi

echo "[mhai-work] 근무 시작: startwork 스킬 호출 / 근무 종료: leave 스킬 호출"
