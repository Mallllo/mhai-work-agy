#!/bin/sh
# leave 기록 검증 — 전부 통과해야 exit 0. 통과 전 퇴근 보고 금지.
cd "$(git rev-parse --show-toplevel)" || exit 1

WORKLOG=docs/context/worklog.md
GOALS=docs/context/goals.md
TODAY=$(date +%F)
HEAD7=$(git rev-parse --short=7 HEAD)
FAIL=0

# 코드블록 내부의 형식 예시는 무시하고 실제 ## 항목만 추출
FIRST=$(awk '/^```/{c=!c; next} c{next} /^## /{n++} n==1{print} n==2{exit}' "$WORKLOG" 2>/dev/null)

if [ -z "$FIRST" ]; then
  echo "FAIL: worklog.md에 항목이 없음"
  FAIL=1
else
  case "$FIRST" in
    *"$TODAY"*) : ;;
    *) echo "FAIL: worklog 최신 항목에 오늘 날짜($TODAY)가 없음"; FAIL=1 ;;
  esac
  case "$FIRST" in
    *"기준 커밋 $HEAD7"*) : ;;
    *) echo "FAIL: worklog 최신 항목의 기준 커밋이 현재 HEAD($HEAD7)가 아님 — 기록 후 커밋하지 말고, 커밋을 먼저 끝낸 뒤 기록할 것"; FAIL=1 ;;
  esac
  for KEY in "완료" "미완" "블로커" "다음 출근"; do
    case "$FIRST" in
      *"$KEY"*) : ;;
      *) echo "FAIL: worklog 최신 항목에 '$KEY' 줄이 없음"; FAIL=1 ;;
    esac
  done
fi

if ! grep -q "최종 갱신: $TODAY" "$GOALS" 2>/dev/null; then
  echo "FAIL: goals.md의 '최종 갱신' 날짜가 오늘($TODAY)이 아님"
  FAIL=1
fi

if [ "$FAIL" -eq 0 ]; then
  echo "OK: 퇴근 기록 검증 통과"
fi
exit $FAIL
