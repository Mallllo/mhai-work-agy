#!/bin/sh
# leave 자동 수집 — worklog 항목에 그대로 쓸 값과 오늘 작업 근거를 결정론적으로 출력
cd "$(git rev-parse --show-toplevel)" || exit 1

# leave 진입 = 사용자의 명시적 퇴근 결정 — goal 루프의 Stop 차단을 해제
if [ -f .mhai-work/on-duty ]; then
  rm -f .mhai-work/on-duty .mhai-work/block-count .mhai-work/last-progress
  echo "(근무 루프 해제됨 — Stop 훅의 goal 미완 차단이 풀렸다. 아래 절차대로 기록·검증 후 퇴근 보고할 것)"
  echo
fi

echo "=== 퇴근 기록용 값 (worklog 항목에 이 값을 그대로 사용) ==="
echo "날짜: $(date +%F)"
echo "브랜치: $(git branch --show-current)"
echo "기준 커밋: $(git rev-parse --short=7 HEAD)"
echo

echo "=== 미커밋 변경 (있으면 사용자에게 커밋 여부 확인 — 임의 커밋 금지) ==="
S=$(git status --short)
if [ -n "$S" ]; then echo "$S"; else echo "(없음)"; fi
echo

echo "=== 최근 커밋 15개 (오늘 작업 대조용) ==="
git log --oneline -15
echo

echo "=== goals.md 현재 상태 ==="
if [ -f docs/context/goals.md ]; then
  grep '^## \|^최종 갱신' docs/context/goals.md
else
  echo "(goals.md 없음)"
fi
