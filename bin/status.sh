#!/usr/bin/env bash
# Check that each CLI is installed and logged in.
set -uo pipefail
CLAUDE="${CLAUDE_BIN:-claude}"
GEMINI="${GEMINI_BIN:-agy}"
CODEX="${CODEX_BIN:-codex}"

check() { # label, command...
  local label="$1"; shift
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "$label: NOT INSTALLED ($1 not found)"
    return
  fi
  if "$@" >/dev/null 2>&1; then
    echo "$label: OK (installed, logged in)"
  else
    echo "$label: installed, LOGIN NEEDED"
  fi
}

check "Claude (director) " "$CLAUDE" auth status
check "Gemini (writer)   " "$GEMINI" models
check "Codex (reviewer)  " "$CODEX" login status
echo
echo "Note: Gemini app/web usage and Antigravity (agy) usage are separate pools."
echo "Use Antigravity for coding/file work and Gemini for text analysis to spread limits."
