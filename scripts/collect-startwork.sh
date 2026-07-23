#!/bin/sh
# startwork 자동 수집 — 지난 근무·기준 커밋 이후 변경·goals·roadmap을 결정론적으로 출력
cd "$(git rev-parse --show-toplevel)" || exit 1

WORKLOG=docs/context/worklog.md
GOALS=docs/context/goals.md
ROADMAP=docs/context/roadmap.md

echo "=== 현재 상태 ==="
echo "날짜: $(date +%F) / 브랜치: $(git branch --show-current) / HEAD: $(git rev-parse --short=7 HEAD)"
echo

echo "=== 지난 근무 (worklog 최신 항목) ==="
# 코드블록 내부의 형식 예시는 무시하고 실제 ## 항목만 추출
FIRST=$(awk '/^```/{c=!c; next} c{next} /^## /{n++} n==1{print} n==2{exit}' "$WORKLOG" 2>/dev/null)
if [ -n "$FIRST" ]; then
  printf '%s\n' "$FIRST"
else
  echo "(기록 없음 — 첫 출근)"
fi
echo

BASE=$(printf '%s\n' "$FIRST" | sed -n 's/.*기준 커밋 \([0-9a-f][0-9a-f]*\).*/\1/p' | head -1)
echo "=== 지난 퇴근(기준 커밋 ${BASE:-없음}) 이후 커밋 ==="
if [ -n "$BASE" ] && git cat-file -e "$BASE" 2>/dev/null; then
  LOG=$(git log --oneline "$BASE"..HEAD)
  if [ -n "$LOG" ]; then echo "$LOG"; else echo "(신규 커밋 없음)"; fi
else
  echo "(기준 커밋을 찾을 수 없음 — 최근 10개 커밋으로 대체)"
  git log --oneline -10
fi
echo

echo "=== 미커밋 변경 ==="
S=$(git status --short)
if [ -n "$S" ]; then echo "$S"; else echo "(없음)"; fi
echo

echo "=== goals.md ==="
if [ -f "$GOALS" ]; then cat "$GOALS"; else echo "(goals.md 없음 — roadmap 기반으로 생성할 것)"; fi
echo

echo "=== roadmap.md ==="
if [ -f "$ROADMAP" ]; then cat "$ROADMAP"; else echo "(roadmap.md 없음)"; fi
