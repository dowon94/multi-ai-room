#!/usr/bin/env bash
# AI 단톡방 한 라운드 실행: 사용자 작업 -> Claude(감독) 지시 -> Gemini(작가) 초안
# -> Claude 검토 -> (필요 시 수정 반복) -> 최종본을 room.md에 기록하고 출력
set -euo pipefail
cd "$(dirname "$0")/.."
CLAUDE="${CLAUDE_BIN:-claude}"
GEMINI="${GEMINI_BIN:-agy}"
TASK="${1:?사용법: round.sh \"작업 내용\" [최대수정횟수]}"
MAX_ROUNDS="${2:-2}"

# 로그인 확인
if ! "$CLAUDE" auth status 2>/dev/null | grep -q '"loggedIn": true'; then
  echo "Claude 로그인이 필요합니다: $CLAUDE auth login" >&2; exit 2
fi
if ! "$GEMINI" models >/dev/null 2>&1; then
  echo "Gemini(Antigravity) 로그인이 필요합니다: $GEMINI login" >&2; exit 2
fi

post() { # 이름, 내용
  printf '\n## %s · %s\n\n%s\n' "$1" "$(date '+%Y-%m-%d %H:%M')" "$2" >> room.md
  printf '\n[%s]\n%s\n' "$1" "$2"
}

ask_claude() { "$CLAUDE" -p "$1" --tools "" --output-format text < /dev/null; }
ask_gemini() { "$GEMINI" -p "$1" --sandbox --output-format text < /dev/null; }

# 공유 기억: 두 AI는 각자 기억하지 않으므로, 진행자가 기록을 매번 함께 전달한다
SHARED_MEMORY="$(cat memory.md 2>/dev/null || true)"
HISTORY="$(tail -c 8000 room.md 2>/dev/null || true)"

post "사용자" "$TASK"

DIRECTOR_ROLE="$(cat roles/claude-director.md)"
WRITER_ROLE="$(cat roles/gemini-writer.md)"

PLAN="$(ask_claude "$DIRECTOR_ROLE

[단톡방 공유 기억]
$SHARED_MEMORY

[이전 단톡방 기록 - 최근 부분, 새 작업과 관련 있을 때만 반영]
$HISTORY

사용자 작업: $TASK

감독으로서 작가(Gemini)에게 내릴 지시를 단톡방 메시지로 써라. 결과물의 구성, 톤, 분량, 꼭 들어갈 내용을 구체적으로 지정하라.")"
post "Claude (감독)" "$PLAN"

DRAFT="$(ask_gemini "$WRITER_ROLE

[단톡방 공유 기억]
$SHARED_MEMORY

사용자 작업: $TASK

감독의 지시:
$PLAN

지시에 따라 결과물을 만들어 단톡방에 올려라.")"
post "Gemini (작가)" "$DRAFT"

for i in $(seq 1 "$MAX_ROUNDS"); do
  REVIEW="$(ask_claude "$DIRECTOR_ROLE

사용자 작업: $TASK
네가 내린 지시:
$PLAN

작가의 결과물:
$DRAFT

검토하라. 이대로 사용자에게 보여줘도 되면 첫 줄에 정확히 APPROVED 라고만 쓰고, 다음 줄부터 한두 문장으로 총평하라.
수정이 필요하면 첫 줄에 정확히 REVISE 라고만 쓰고, 다음 줄부터 작가에게 보낼 구체적인 수정 지시를 써라.")"
  post "Claude (감독)" "$REVIEW"
  if printf '%s' "$REVIEW" | head -1 | grep -q APPROVED; then
    post "진행자" "감독 승인 완료. 위 최종본을 확인해 주세요."
    exit 0
  fi
  DRAFT="$(ask_gemini "$WRITER_ROLE

[단톡방 공유 기억]
$SHARED_MEMORY

사용자 작업: $TASK
감독의 수정 지시:
$REVIEW

이전 결과물:
$DRAFT

수정 지시를 반영한 최종본 전체를 다시 올려라.")"
  post "Gemini (작가)" "$DRAFT"
done

post "진행자" "수정 횟수(${MAX_ROUNDS}회)에 도달했습니다. 위 최신본을 확인해 주세요. 더 다듬으려면 작업을 다시 맡겨 주세요."
