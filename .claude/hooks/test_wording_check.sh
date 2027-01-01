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

# Markdown written by a command: PreToolUse, then the change, then PostToolUse.
export TMPDIR="$work/tmp"; mkdir "$TMPDIR"
repo="$work/repo"; git init -q -b main "$repo"
g() { git -C "$repo" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
printf '元からある届け先\n' >"$repo/old.md"; g add -A; g commit -qm a
git -C "$repo" update-ref refs/remotes/origin/main HEAD; git -C "$repo" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
n=0
event() { # event name, command, tool name
  jq -n --arg e "$1" --arg c "$2" --arg t "$3" --arg d "$repo" --arg i "id$n" \
    '{hook_event_name:$e,tool_name:$t,tool_use_id:$i,session_id:"s",cwd:$d,tool_input:{command:$c}}' | "$here/wording-check.py"
}
expect_run() { # report|pass, description, command as the hook sees it, function that makes the change, tool name, event
  n=$((n + 1)); event PreToolUse "$3" "${5:-Bash}" >/dev/null; "$4"
  out="$(event "${6:-PostToolUse}" "$3" "${5:-Bash}")"
  case "$out" in *additionalContext*) got=report ;; *systemMessage*) got=warn ;; '') got=pass ;; *) got=other ;; esac
  if [ "$got" = "$1" ]; then echo "ok: $2"; else echo "FAIL: $2 (got $got, want $1)"; fails=$((fails + 1)); fi
}
mkdir "$work/out"
c1() { printf '届け先 1\n' >"$work/out/a.md"; }
expect_run report "redirect outside a repository" "O=$work/out; echo x > \"\$O/a.md\"" c1
expect_run pass "the same line again" "O=$work/out; echo x > \"\$O/a.md\"" c1
expect_run pass "reading only" "cat $work/out/a.md" true
c2() { printf '届け先 2\n' >"$repo/script.md"; }
expect_run report "script whose command has no path" "python3 gen.py" c2
c3() { printf '追記\n' >>"$repo/old.md"; }
expect_run pass "line that origin already has" "echo 追記 >> old.md" c3
c4() { printf '新しい届け先\n' >>"$repo/old.md"; }
expect_run report "new line in the same file" "sed -i '' s/a/b/ old.md" c4
c5() { printf '届け先 5\n' >"$repo/done.md"; g add -A; g commit -qm b; }
expect_run report "written and committed at once" "./update.sh && git commit -qam b" c5
c6() { mkdir -p "$repo/sub"; printf '届け先 6\n' >"$repo/sub/日本語 の名前.md"; }
expect_run report "untracked folder and a name with a space" "./gen" c6
c7() { printf '届け先 7\n' >"$repo/patch.md"; }
expect_run report "apply_patch of Codex" "*** Begin Patch
*** Add File: patch.md
+届け先 7
*** End Patch" c7 apply_patch
c8() { printf '届け先 8\n' >"$repo/failed.md"; }
expect_run report "command that failed after writing" "echo x > failed.md; false" c8 Bash PostToolUseFailure
c10() { printf '届け先 10\n' >"$work/out/Release Notes.md"; }
expect_run report "quoted path with a space" "echo x > \"$work/out/Release Notes.md\"" c10
c13() { printf '届け先 13\n' >"$work/out/Release Notes.md"; }
expect_run report "path with an escaped space" "echo x > $work/out/Release\\ Notes.md" c13
c14() { for _ in $(seq 21); do printf '届け先と'; done >"$repo/one-line.md"; }
expect_run report "many findings in one line" "./gen" c14
expect_run report "the rest of the line comes up next time" "./gen" c14
c11() { printf '届け先 11\n' >"$work/out/home.md"; }
mise="$HOME/.local/share/mise/installs"
HOME="$work" WORDING_TEXTLINT="$mise/npm-textlint/latest/node_modules/.bin/textlint" PATH="$PATH:$mise/node/latest/bin" \
  expect_run report "path under \$HOME" "echo x > \"\$HOME/out/home.md\"" c11
c12() { for i in $(seq 25); do echo "届け先 12-$i"; done >"$repo/many.md"; }
expect_run report "more findings than are shown" "./gen" c12
expect_run report "the rest come up next time" "./gen" c12
expect_run pass "nothing is left after that" "./gen" c12
out="$(event PreToolUse "*** Update File: x.md
 gh issue comment 1 --body 届け先" apply_patch)"
[ -z "$out" ] && echo "ok: a patch is not read as a command" || { echo "FAIL: a patch is read as a command"; fails=$((fails + 1)); }
event PreToolUse "" Bash >/dev/null
long="$(head -c 60000 /dev/zero | tr '\0' a)"; SECONDS=0; event PostToolUse "$long" Bash >/dev/null
[ "$SECONDS" -lt 2 ] && echo "ok: long run without spaces" || { echo "FAIL: long run took ${SECONDS}s"; fails=$((fails + 1)); }
c9() { printf '連携先\n' >"$repo/clean.md"; }
expect_run pass "clean file" "echo x > clean.md" c9
WORDING_TEXTLINT=/nope expect_run pass "no Markdown written, textlint not started" "ls" true
WORDING_TEXTLINT=/nope expect_run warn "missing textlint is reported for commands" "echo x > clean.md" c9
[ -z "$(find "$TMPDIR" -name 'start-id*')" ] && echo "ok: start times are removed" || { echo "FAIL: start times remain"; fails=$((fails + 1)); }

if [ "$fails" -eq 0 ]; then echo "all tests passed"; else echo "$fails failed"; exit 1; fi
