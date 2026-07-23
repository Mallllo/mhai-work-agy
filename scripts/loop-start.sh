#!/bin/sh
# 근무 루프 시작 — 승인된 goal ID를 상태 파일에 기록. 이후 Stop 훅(check-goal-loop.sh)이
# 승인 goal 전부 완료/중단 전에는 세션 정지를 차단한다.
cd "$(git rev-parse --show-toplevel)" || exit 1

GOALS=docs/context/goals.md
[ $# -ge 1 ] || { echo "사용법: loop-start.sh <goal ID>...   예: loop-start.sh G-1 G-3"; exit 1; }
[ -f "$GOALS" ] || { echo "FAIL: $GOALS 가 없음 — startwork 스킬 1단계(goal 동기화)를 먼저 수행할 것"; exit 1; }

for ID in "$@"; do
  if ! grep -Eq "^## $ID( |:|$)" "$GOALS"; then
    echo "FAIL: goals.md에 '## $ID' 절이 없음 — work-conventions 형식(## G-N: 제목)으로 goal을 먼저 기록할 것"
    exit 1
  fi
done

mkdir -p .mhai-work
printf '*\n' > .mhai-work/.gitignore
{
  echo "date: $(date +%F)"
  for ID in "$@"; do echo "$ID"; done
} > .mhai-work/on-duty
rm -f .mhai-work/block-count .mhai-work/last-progress

echo "OK: 근무 루프 시작 — 승인 goal: $*"
echo "(승인 goal이 전부 '완료' 또는 '중단' 상태가 되기 전에는 Stop 훅이 세션 정지를 차단한다)"
