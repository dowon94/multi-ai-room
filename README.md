# Multi-AI Room — director, writer, reviewer

If you subscribe to multiple AIs and keep copy-pasting between chat windows, put them in one room with assigned roles.
The director briefs, the writer drafts, the director reviews and rejects — one script runs the whole round.

> Unofficial template. Not affiliated with or endorsed by any AI provider mentioned.
> Install each tool through its official channel and sign in with your own accounts.

## The setup
- **Facilitator** (you, or an agent like Muse): passes work around, keeps records and shared memory
- **Director** (Claude Code CLI): writes the brief, reviews the draft, approves or rejects
- **Writer** (Antigravity CLI `agy`): drafts from the brief, applies feedback
- **Coder/reviewer** (optional, e.g. Codex): code work and edge-case checks — role file included

Design points:
1. Each AI runs through its official CLI under your own accounts. The script only calls them in sequence — no credentials are collected or proxied.
2. None of them keep long-term memory across rounds, so `memory.md` (shared memory) and `room.md` (transcript) are passed into every round.

## Requirements
- Two or more paid AI subscriptions recommended (free tiers hit limits too fast for continuous collaboration)
- Claude Code CLI installed, then `claude auth login`
- Antigravity CLI installed, then `agy login`
- bash environment (macOS / Linux / WSL)

If the CLIs are not on your PATH, point to them explicitly:
```bash
CLAUDE_BIN=/path/to/claude GEMINI_BIN=/path/to/agy bin/round.sh "your task"
```

## Usage
```bash
bin/round.sh "Draft an intro post for our new product" 2
```
Flow: task in → director briefs → writer drafts → director reviews → (revise loop on rejection) → done on approval.
Every message is appended to `room.md`. The second argument is the max number of revisions (default 2).

## Files
- `bin/round.sh` — round runner script
- `roles/` — director / writer / coder role files in English (edit to taste)
- `roles/ko/` — Korean versions of the role files
- `memory.md` — shared memory template (decisions, preferences, context passed into every round)
- `room.md` — room transcript (appended automatically)

## Safety defaults
- Both AIs answer in text only, no tool/file changes (Claude `--tools ""`, Gemini `--sandbox`).
- External actions (sending email, payments, deletions, publishing) are banned in the role files.

## Starting with Muse
Using Muse as the facilitator works well. New users can only redeem an invite code within 48 hours of joining, so save a code before you sign up.
- Join: https://muse.ai/join
- Invite code: **RAFVED**
- Disclosure: if you use this code, both you and the author may receive a token bonus. Terms on Muse's invite screen apply and the bonus is not guaranteed. Codes are free — never pay anyone for one.

## License
MIT. Check and follow each AI provider's own terms.

---

한국어 설명은 [README.ko.md](README.ko.md)를 보세요.
