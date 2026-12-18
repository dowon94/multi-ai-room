#!/usr/bin/env bash
# One multi-AI room round:
# task -> director brief -> writer draft -> (optional reviewer critique)
# -> director review -> revise loop -> final draft recorded in room.md
#
# Optional env vars:
#   CLAUDE_BIN / GEMINI_BIN / CODEX_BIN   CLI paths (default: claude / agy / codex)
#   USE_REVIEWER=0                        disable the Codex reviewer step
#   MEMORY_UPDATE=1                       append extracted decisions to memory.md
set -euo pipefail
cd "$(dirname "$0")/.."
CLAUDE="${CLAUDE_BIN:-claude}"
GEMINI="${GEMINI_BIN:-agy}"
CODEX="${CODEX_BIN:-codex}"
TASK="${1:?Usage: round.sh \"task\" [max_revisions]}"
MAX_ROUNDS="${2:-2}"

# Login checks
if ! "$CLAUDE" auth status 2>/dev/null | grep -q '"loggedIn": true'; then
  echo "Claude login required: $CLAUDE auth login" >&2; exit 2
fi
if ! "$GEMINI" models >/dev/null 2>&1; then
  echo "Gemini (Antigravity) login required: $GEMINI login" >&2; exit 2
fi
# Reviewer is optional: only used when the CLI exists and is logged in
USE_REVIEWER="${USE_REVIEWER:-1}"
if [ "$USE_REVIEWER" = "1" ] && ! command -v "$CODEX" >/dev/null 2>&1; then
  USE_REVIEWER=0
fi

post() { # name, content
  printf '\n## %s · %s\n\n%s\n' "$1" "$(date '+%Y-%m-%d %H:%M')" "$2" >> room.md
  printf '\n[%s]\n%s\n' "$1" "$2"
}

ask_claude() { "$CLAUDE" -p "$1" --tools "" --output-format text < /dev/null; }
ask_gemini() { "$GEMINI" -p "$1" --sandbox --output-format text < /dev/null; }
ask_codex()  { "$CODEX" exec --sandbox read-only "$1" < /dev/null; }

# Retry once on empty response (observed in real rounds: writer returned nothing)
ask_retry() { # function name, prompt
  local out
  out="$("$1" "$2" || true)"
  if [ -z "$(printf '%s' "$out" | tr -d '[:space:]')" ]; then
    echo "(empty response, retrying once)" >&2
    out="$("$1" "$2" || true)"
  fi
  printf '%s' "$out"
}

# Shared memory: the AIs keep no long-term memory, so pass it every round
SHARED_MEMORY="$(cat memory.md 2>/dev/null || true)"
HISTORY="$(tail -c 8000 room.md 2>/dev/null || true)"

post "User" "$TASK"

DIRECTOR_ROLE="$(cat roles/claude-director.md)"
WRITER_ROLE="$(cat roles/gemini-writer.md)"
REVIEWER_ROLE="$(cat roles/codex-coder.md 2>/dev/null || true)"

PLAN="$(ask_retry ask_claude "$DIRECTOR_ROLE

[Shared memory]
$SHARED_MEMORY

[Recent room transcript - use only if relevant]
$HISTORY

User task: $TASK

As director, write the brief for the writer as a chat message. Specify structure, tone, length, and must-include points. Reply in the user's language.")"
post "Claude (director)" "$PLAN"

DRAFT="$(ask_retry ask_gemini "$WRITER_ROLE

[Shared memory]
$SHARED_MEMORY

User task: $TASK

Director's brief:
$PLAN

Produce the deliverable and post it to the room. Reply in the user's language.")"
post "Gemini (writer)" "$DRAFT"

finish() { # status line
  post "Facilitator" "$1"
  # Handoff note: current state for the next AI or the next session
  {
    printf '# Handoff · %s\n\n' "$(date '+%Y-%m-%d %H:%M')"
    printf -- '- Task: %s\n' "$TASK"
    printf -- '- Status: %s\n' "$1"
    printf -- '- Full transcript: room.md (latest entries)\n'
    printf -- '- Next: user reviews the final draft; rerun round.sh with feedback to revise.\n'
  } > handoff.md
  # Optional: extract decisions into shared memory
  if [ "${MEMORY_UPDATE:-0}" = "1" ]; then
    DECISIONS="$(ask_retry ask_claude "From this task and final draft, extract up to 3 durable decisions or preferences as short bullet lines. If none, output exactly NONE.

Task: $TASK

Final draft:
$DRAFT" || true)"
    if [ -n "$DECISIONS" ] && ! printf '%s' "$DECISIONS" | grep -q '^NONE'; then
      printf '\n## %s\n%s\n' "$(date '+%Y-%m-%d')" "$DECISIONS" >> memory.md
      echo "(memory.md updated)" >&2
    fi
  fi
}

for i in $(seq 1 "$MAX_ROUNDS"); do
  CRITIQUE=""
  if [ "$USE_REVIEWER" = "1" ]; then
    CRITIQUE="$(ask_retry ask_codex "$REVIEWER_ROLE

User task: $TASK
Director's brief:
$PLAN

Writer's draft:
$DRAFT

Review as an independent reviewer: list concrete problems and edge cases only, briefly. If none, say so. Reply in the user's language." || true)"
    if [ -n "$(printf '%s' "$CRITIQUE" | tr -d '[:space:]')" ]; then
      post "Codex (reviewer)" "$CRITIQUE"
    else
      CRITIQUE=""
    fi
  fi

  REVIEW="$(ask_retry ask_claude "$DIRECTOR_ROLE

User task: $TASK
Your brief:
$PLAN

Writer's draft:
$DRAFT

Reviewer's critique (may be empty):
$CRITIQUE

Review the draft. If it is ready to show the user, write exactly APPROVED on the first line, then a one or two sentence summary.
If revision is needed, write exactly REVISE on the first line, then concrete revision instructions for the writer.
Reply in the user's language.")"
  post "Claude (director)" "$REVIEW"
  if printf '%s' "$REVIEW" | head -1 | grep -q APPROVED; then
    finish "Director approved. See the final draft above."
    exit 0
  fi
  DRAFT="$(ask_retry ask_gemini "$WRITER_ROLE

[Shared memory]
$SHARED_MEMORY

User task: $TASK
Director's revision instructions:
$REVIEW

Previous draft:
$DRAFT

Post the full revised deliverable. Reply in the user's language.")"
  post "Gemini (writer)" "$DRAFT"
done

finish "Revision cap (${MAX_ROUNDS}) reached. See the latest draft above; rerun with feedback to refine further."
