#!/bin/bash
# PostToolUse hook: check that a plan document reads without opening its
# details, and hand the findings back to the model.
#
# Only mechanical properties are checked: missing, thin and prose-only summaries,
# and brackets in headings. English words are deliberately not reported. Asking
# for Japanese made the writer invent words nobody uses ("鎖" for `chain`).
#
# Scope is deliberately narrow -- plan documents only. Applied to every markdown
# file the warnings would become background noise and stop being read.
#
# Exits 0 in every path. A checker must never break the turn.
set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0

payload="$(cat)"
file="$(printf '%s' "$payload" | jq -r '.tool_input.file_path // .tool_response.filePath // empty' 2>/dev/null)"
[ -n "$file" ] && [ -f "$file" ] || exit 0

case "$file" in
  */plans/*.md|*/plan-*.md|*/docs/plan*.md) ;;
  *) exit 0 ;;
esac

# MIN は空白を除いた文字数。良い例が 254、明らかに薄いものが 54〜89 だったので
# その間に置いた。
findings="$(awk -v MIN=150 '
function flush(  n, body, name) {
  if (head == "") return
  name = head; sub(/^#+ /, "", name)
  if (head ~ /（/ || head ~ /\(/)
    print "見出しに括弧: " name " — 修飾は ` — ` で繋ぎ、日付や但し書きは要約へ"
  body = buf
  gsub(/[ \t\r\n]/, "", body)
  if (body == "") { print "要約が無い: " name " — 見出しの直後に要約、その後に details"; return }
  n = length(body)
  if (n < MIN) print "要約が薄い（" n " 字）: " name " — 詳細を開かずに中身が分かる水準に"
  else if (buf !~ /\|/ && buf !~ /(^|\n)[ \t]*[-*0-9]/)
    print "要約が文章だけ: " name " — 表・箇条書き・太字で見て分かる形に"
}
BEGIN {
  head = ""; buf = ""; depth = 0
}
/^#{2,6} / { flush(); head = $0; buf = ""; depth = 0; next }
/^[ \t]*<details/ { depth++; next }
/^[ \t]*<\/details>[ \t]*$/ { depth--; next }
{ if (head != "" && depth == 0) buf = buf "\n" $0 }
END { flush() }
' "$file" 2>/dev/null | head -20)"

[ -n "$findings" ] || exit 0

jq -n --arg f "$findings" '{
  hookSpecificOutput: {
    hookEventName: "PostToolUse",
    additionalContext: ("[plan の書式] 詳細を開かずに読める形に直してください。\n" + $f)
  }
}'
