#!/bin/bash
# SessionStart hook: tell the user, in one line, when harvest-lessons is overdue.
#
# It only reads .last-run (unix seconds, written by the skill). It never runs the
# harvest: every outcome of that skill needs the user's approval.
#
# systemMessage is shown to the user; additionalContext would only reach the model.
#
# Exits 0 in every path. A reminder must never break the session.
set -uo pipefail

INTERVAL_DAYS=15

# Unattended runs have nobody to remind, and their output is read by scripts.
[ -z "${GITHUB_ACTIONS:-}" ] || exit 0
# An interactive terminal session is `cli`; `claude -p` is `sdk-cli`.
[ "${CLAUDE_CODE_ENTRYPOINT:-}" = "cli" ] || exit 0

last="$(cat "${HARVEST_LAST_RUN:-$HOME/.claude/skills/harvest-lessons/.last-run}" 2>/dev/null)"
now="$(date +%s)" || exit 0

if [[ "$last" =~ ^[1-9][0-9]{0,10}$ ]] && [ "$last" -le "$now" ]; then
  days=$(((now - last) / 86400))
  [ "$days" -ge "$INTERVAL_DAYS" ] || exit 0
  why="前回から ${days} 日たちました"
else
  # Missing, malformed, or in the future: none of them proves a recent run.
  why="前回の実行日が分かりません"
fi

printf '{"systemMessage":"振り返りの時期です（%s）。「ログから教訓を抽出して」と頼むと始まります。"}\n' "$why"
exit 0
