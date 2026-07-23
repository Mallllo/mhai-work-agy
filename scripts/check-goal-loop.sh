#!/bin/sh
# Stop 훅 — 근무 중(.mhai-work/on-duty)이면 승인 goal이 전부 완료/중단/보류가 될 때까지
# 세션 정지를 차단해 goal 루프를 지속시킨다.
# 무한 루프 방지: 미완 goal 절에 아무 변경(진전) 없이 연속 10회 차단되면 정지를 허용한다.
INPUT=$(cat)  # 훅 stdin JSON 소비 (사용하지 않음)

cd "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || exit 0
STATE=.mhai-work/on-duty
GOALS=docs/context/goals.md
[ -f "$STATE" ] || exit 0
[ -f "$GOALS" ] || exit 0

# 이전 날짜의 잔류 상태는 차단하지 않고 청소한다 (goal 인계는 goals.md·worklog.md가 담당)
if [ "$(head -1 "$STATE")" != "date: $(date +%F)" ]; then
  rm -f "$STATE" .mhai-work/block-count .mhai-work/last-progress
  exit 0
fi

PENDING=""
PENDSEC=""
while IFS= read -r ID; do
  case "$ID" in date:*|"") continue ;; esac
  # goal 절에서 '- 상태:' 줄의 첫 토큰(상태값)만 추출 — 부가 설명·다른 줄의 단어에 오염되지 않게
  ST=$(awk -v id="$ID" 'BEGIN{pat="^## " id "( |:|$)"}
       $0 ~ pat {f=1; next}
       f && /^## / {exit}
       f && /^- 상태:/ {sub(/^- 상태:[ \t]*/, ""); print $1; exit}' "$GOALS")
  case "$ST" in
    완료|중단|보류) : ;;
    *)
      PENDING="$PENDING $ID"
      # 미완 goal의 절 내용을 진전 판정용으로 수집 (무관한 부분 편집으로는 카운터가 리셋되지 않게)
      SEC=$(awk -v id="$ID" 'BEGIN{pat="^## " id "( |:|$)"}
           $0 ~ pat {f=1}
           f && /^## / && $0 !~ pat {exit}
           f {print}' "$GOALS")
      PENDSEC="$PENDSEC
$SEC"
      ;;
  esac
done < "$STATE"

if [ -z "$PENDING" ]; then
  rm -f .mhai-work/block-count .mhai-work/last-progress
  exit 0
fi

# 진전 감지: 미완 goal 절이 지난 차단 이후 변경(상태·진행 메모 갱신)됐으면 카운터 리셋
SNAP=$(printf '%s' "$PENDSEC" | cksum)
LAST=$(cat .mhai-work/last-progress 2>/dev/null)
COUNT=$(cat .mhai-work/block-count 2>/dev/null || echo 0)
if [ "$SNAP" != "$LAST" ]; then
  COUNT=0
  printf '%s\n' "$SNAP" > .mhai-work/last-progress
fi

if [ "$COUNT" -ge 10 ]; then
  echo "[mhai-work] 연속 무진전 차단 한도(10회) 도달 — 루프를 중단하고 정지를 허용함. 미완 goal은 다음 startwork 스킬에서 이어받음"
  exit 0
fi

echo $((COUNT + 1)) > .mhai-work/block-count
{
  echo "[mhai-work] 승인된 goal이 아직 완료되지 않음:$PENDING"
  echo "goals.md의 완료 기준을 goal-verifier 서브에이전트 판정('통과')으로 확인하고 해당 goal의 '- 상태: 완료'를 갱신할 때까지 작업을 계속하라."
  echo "사용자 결정이 필요한 블로커거나 동일 원인 3회 실패면 해당 goal의 상태를 '중단'으로 바꾸고 사유를 기록한 뒤 보고하라."
  echo "퇴근 절차는 leave 스킬을 호출 (진입 시 루프 차단이 해제된다)."
} >&2
exit 2
