#!/bin/bash
# Tests for wording-check.py. Run: bash .claude/hooks/test_wording_check.sh
set -uo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fails=0
# The commands below are data for the hook. Should a quoting mistake ever run
# one, this stub answers instead of the real gh.
mkdir "$work/bin"; printf '#!/bin/sh\necho "gh must not run" >&2; exit 97\n' >"$work/bin/gh"
chmod +x "$work/bin/gh"; PATH="$work/bin:$PATH"
run() { jq -n --arg c "$1" --arg d "$work" '{cwd:$d,tool_input:{command:$c}}' | "$here/wording-check.py"; }
expect() { # deny|pass|warn, description, command
  out="$(run "$3")"
  case "$out" in *'"deny"'*) got=deny ;; *systemMessage*) got=warn ;; '') got=pass ;; *) got=other ;; esac
  if [ "$got" = "$1" ]; then echo "ok: $2"; else echo "FAIL: $2 (got $got, want $1)"; fails=$((fails + 1)); fi
}
bt='`'

# Sentences built around the wording the user rejected.
expect deny "chain" 'gh pr comment 1 --body "3 つの処理を鎖でつなぐ"'
expect deny "destination" 'gh issue create --title "x" --body "通知の届け先を設定する"'
expect deny "export" 'gh pr edit 1 -b "CSV に持ち出す"'
expect deny "wrap" 'gh pr review 1 --comment --body="Client を包んで並べる"'
expect deny "title" 'gh pr create -t "変更要求を直す" -b ok'

expect pass "compounds" 'gh pr comment 1 --body "閉鎖と連鎖と封鎖"'
expect deny "compound and the word in one line" 'gh pr comment 1 --body "閉鎖した後に鎖をたどる"'
expect pass "carrying a device out" 'gh pr comment 1 --body "端末を持ち出す手配"'
expect pass "carrying documents out" 'gh pr comment 1 --body "社外に書類を持ち出す手順"'
expect pass "shell comment" "# gh pr comment 1 --body '届け先'
gh pr view 1"
expect pass "gh as an argument" "echo gh pr comment 1 --body '届け先'"
expect pass "unrelated heredoc" "cat <<'EOF'
届け先
EOF
printf ok | gh pr comment 1 -F -"
expect deny "heredoc through a pipe" "cat <<'EOF' | gh pr comment 1 -F -
届け先
EOF"
expect deny "repo flag first" "gh -R o/r pr comment 1 -b '届け先'"
expect deny "attached short flag" "gh pr comment 1 -b'届け先'"
expect deny "after && and an assignment" "true 2>&1 && X=1 gh pr comment 1 -b '届け先' >/dev/null 2>&1"
expect deny "command substitution" "u=\$(gh issue create --title a --body '届け先')"
expect pass "nested fence" "gh pr comment 1 --body '
${bt}${bt}${bt}${bt}md
${bt}${bt}${bt}sh
届け先
${bt}${bt}${bt}
${bt}${bt}${bt}${bt}
'"
expect pass "inline code" "gh pr comment 1 --body '${bt}届け先${bt} を直した'"
expect pass "quoted mention" 'gh pr comment 1 --body "「届け先」を「連携先」に変えた"'
expect deny "quoted longer phrase" 'gh pr comment 1 --body "「届け先の設定」を開く"'
expect pass "fence and quote" "gh pr comment 1 --body '
${bt}${bt}${bt}
届け先
${bt}${bt}${bt}
> 届け先
'"

expect deny "heredoc in --body, with quotes inside" "gh pr create --title t --body \"\$(cat <<'EOF'
He said \"it's\" 届け先
EOF
)\""
expect deny "heredoc on stdin" "gh pr comment 1 --body-file - <<'EOF'
届け先
EOF"
printf '届け先\n' >"$work/old.md"; printf '連携先\n' >"$work/good.md"
expect deny "relative file" 'gh pr comment 1 -F old.md'
expect pass "clean file" 'gh pr comment 1 --body-file good.md'
expect deny "file written in the same command" "cat > \$F <<'EOF'
届け先
EOF
gh pr comment 1 --body-file \"\$F\""
expect pass "file rewritten in the same command" "cat > old.md <<'EOF'
連携先
EOF
gh pr comment 1 --body-file old.md"
expect deny "file appended to in the same command" "cat >> old.md <<'EOF'
補足
EOF
gh pr comment 1 --body-file old.md"
expect pass "fence in a list" "gh pr comment 1 --body '
- ${bt}${bt}${bt}text
  届け先
  ${bt}${bt}${bt}
'"
expect pass "edit script" "python3 - <<'EOF'
s.replace('届け先','連携先')
EOF
gh pr comment 1 --body-file \"\$F\""
expect pass "after cd to a folder without the file" 'cd / && gh pr comment 1 -F old.md'
mkdir "$work/sub"; printf '届け先\n' >"$work/sub/body.md"
expect deny "after cd to the folder of the file" 'cd sub && gh pr comment 1 -F body.md'
expect pass "after cd to an unknown folder" 'cd "$D" && gh pr comment 1 -F old.md'
expect deny "body starting with a heading" "gh pr comment 1 --body '# 届け先'"
expect deny "heading inside double quotes" 'gh pr comment 1 --body "ok
# 届け先"'
expect deny "stdin from a file" 'gh pr comment 1 -F - < old.md'
expect pass "heredoc after the pipe" "printf ok | gh pr comment 1 -F - | cat <<'EOF'
届け先
EOF"
expect pass "heredoc only shown, file unknown" "cat <<'EOF'
届け先
EOF
gh pr comment 1 -F \"\$F\""

expect pass "not a post" 'gh pr list --search 届け先'
expect pass "other command" 'echo 届け先; gh pr view 1'
expect pass "broken quoting" "gh pr comment 1 --body 'it"
expect deny "file in a variable set by the same command" "S=\$PWD; D=$work
cat > other.md <<'EOF'
ok
EOF
gh pr comment 1 -F \"\$D/old.md\""
expect pass "clean file in a variable, listed wording saved elsewhere" "D=$work
cat > list.yml <<'EOF'
届け先
EOF
gh pr comment 1 -F \"\$D/good.md\""
expect deny "emphasis and link" 'gh pr comment 1 --body "*届け先* と [届け先](https://example.com)"'
expect deny "text in an HTML tag" 'gh pr comment 1 --body "<details><summary>届け先</summary>"'
expect deny "listed wording inside a longer quotation" 'gh pr comment 1 --body "「窓口サーバの設定」を開く"'
expect deny "listed phrase inside a longer quotation" 'gh pr comment 1 --body "「CSV に持ち出す設定」を見直す"'
expect deny "same file written two ways" "F=./good.md
cat >> good.md <<'EOF'
届け先
EOF
gh pr comment 1 -F \"\$F\""
expect pass "quoted phrase" 'gh pr comment 1 --body "「CSV に持ち出す」を例に挙げる"'
expect deny "file in a variable, appended by name" "F=good.md
cat >> good.md <<'EOF'
届け先
EOF
gh pr comment 1 -F \"\$F\""
expect pass "file in a variable, rewritten by name" "F=old.md
cat > old.md <<'EOF'
連携先
EOF
gh pr comment 1 -F \"\$F\""
expect pass "misheard caption" 'gh pr comment 1 --body "決鎖に向けて"'

# A checker that cannot run says so.
WORDING_TEXTLINT=/nope expect warn "missing textlint is reported" 'gh pr comment 1 --body ok'
printf '{"rules":{"prh":{"rulePaths":["./broken.yml"]}}}' >"$work/broken.json"; printf 'x: [' >"$work/broken.yml"
WORDING_CONFIG="$work/broken.json" expect warn "broken word list is reported" 'gh pr comment 1 --body ok'
printf 'version: 1\nrules: []\n' >"$work/broken.yml"
WORDING_CONFIG="$work/broken.json" expect warn "empty word list is reported" 'gh pr comment 1 --body ok'
WORDING_TEXTLINT=/nope expect pass "other commands do not start textlint" 'ls'

# Markdown files, after Write and Edit.
expect_file() { # report|pass|warn, description, file name, new_string (omit for Write)
  out="$(jq -n --arg f "$work/$3" --arg n "${4-}" --argjson edit "$([ $# -gt 3 ] && echo true || echo false)" \
    '{hook_event_name:"PostToolUse",tool_input:({file_path:$f}+(if $edit then {new_string:$n} else {} end))}' | "$here/wording-check.py")"
  case "$out" in *additionalContext*) got=report ;; *systemMessage*) got=warn ;; '') got=pass ;; *) got=other ;; esac
  if [ "$got" = "$1" ]; then echo "ok: $2"; else echo "FAIL: $2 (got $got, want $1)"; fails=$((fails + 1)); fi
}
printf '# 見出し\n\n通知の届け先を設定する。\n\n新しい行。\n' >"$work/doc.md"; cp "$work/doc.md" "$work/doc.txt"
expect_file report "written file" doc.md
expect_file pass "written clean file" good.md
expect_file pass "not Markdown" doc.txt
expect_file report "edit that adds the wording" doc.md "届け先を設定"
expect_file pass "edit elsewhere in the file" doc.md "新しい行。"
patched() { # description, first changed line, want
  out="$(jq -n --arg f "$work/doc.md" --argjson n "$2" '{hook_event_name:"PostToolUse",tool_input:{file_path:$f,new_string:"設定"},
    tool_response:{structuredPatch:[{newStart:$n,lines:["-旧","+新"]}]}}' | "$here/wording-check.py")"
  case "$out" in *additionalContext*) got=report ;; '') got=pass ;; *) got=other ;; esac
  if [ "$got" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1 (got $got, want $3)"; fails=$((fails + 1)); fi
}
patched "patch on the line with the wording" 3 report
patched "patch on another line that shares the new text" 5 pass
expect_file pass "deletion" doc.md ""
WORDING_TEXTLINT=/nope expect_file warn "missing textlint is reported for files" doc.md

if [ "$fails" -eq 0 ]; then echo "all tests passed"; else echo "$fails failed"; exit 1; fi
