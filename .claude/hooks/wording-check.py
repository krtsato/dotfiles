#!/usr/bin/env python3
"""Refuse a `gh` post that uses wording the user has already rejected.

PreToolUse hook for Bash. wording.tsv lists the rejected wording, one
`regex<TAB>replacement` per line. Only wording the user has rejected belongs
there: a list of everything that might sound machine-written would flag normal
Japanese, and removing all of it makes the text unnatural in another way.

Checked:  gh pr|issue create|edit|comment and gh pr review, in --title, --body
          and --body-file (also -t, -b, -F and the --flag=value forms). A
          here-document inside the value is read too.
          For stdin, the here-document fed to it is read. When the file is a
          shell variable or not written yet, every here-document of the same
          command is read, except scripts
          (an edit script also holds the wording it removes).
Passed:   `gh api`, and text that is in neither place. It is not known here.
Ignored:  fenced code, inline code, quoted lines, and wording that is the whole
          content of 「」, so that the wording itself can be discussed.

Posting is refused rather than reported afterwards, because by then other
people can already read it.

A list that cannot be read is shown to the user and the post goes through: a
checker that stops working silently looks the same as one that finds nothing.
Any other failure exits 0. A checker must never break the turn.
"""

import json
import os
import re
import shlex
import sys

LIST = os.environ.get("WORDING_LIST") or os.path.join(os.path.dirname(os.path.realpath(__file__)), "wording.tsv")
VERBS = {"pr": {"create", "edit", "comment", "review"}, "issue": {"create", "edit", "comment"}}
TEXT_FLAGS = {"--title", "-t", "--body", "-b"}
FILE_FLAGS = {"--body-file", "-F"}
OPERATORS = ";&|()<>\n"

HEREDOC = re.compile(r"<<-?[ \t]*(['\"]?)(\w+)\1([^\n]*)\n(.*?)(?:\n[ \t]*\2(?=\s|\)|$)|\Z)", re.S)
INTERPRETER = re.compile(r"\b(python[\d.]*|node|ruby|perl|bash|zsh|sh)\b[^\n;&|]*$")
FENCE = re.compile(r"^[ \t]*(`{3,}|~{3,}).*?(?:^[ \t]*\1|\Z)", re.S | re.M)
PLACEHOLDER = re.compile(r"HEREDOC_(\d+)_")
INLINE = re.compile(r"(`+)(?!`).*?(?<!`)\1(?!`)")
QUOTE = re.compile(r"^[ \t]*>.*$", re.M)


def load_list():
    with open(LIST, encoding="utf-8") as f:
        rows = [line.rstrip("\n").split("\t") for line in f if line.strip() and not line.startswith("#")]
    rules = [(re.compile(pattern), replacement) for pattern, replacement in rows]
    if not rules:
        raise ValueError("empty list")
    return rules


def split_command(command):
    """Return (tokens, heredocs, documents). Each heredoc body is replaced by a
    placeholder token first, because quotes inside it are not shell syntax.
    documents are the heredocs that are not scripts."""
    heredocs = []
    documents = []

    def stash(match):
        if not INTERPRETER.search(match.string[:match.start()]):
            documents.append(match.group(4))
        heredocs.append(match.group(4))
        return f" HEREDOC_{len(heredocs) - 1}_ {match.group(3)}\n"

    command = HEREDOC.sub(stash, command).replace("\\\n", " ")
    lexer = shlex.shlex(command, posix=True, punctuation_chars=OPERATORS)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    return list(lexer), heredocs, documents


def split_pipelines(tokens):
    """Yield pipelines as lists of commands, each a list of tokens."""
    pipeline, words, comment = [], [], False
    for token in tokens + ["\n"]:
        if comment and "\n" not in token:
            continue
        comment = False
        if set(token) <= set(OPERATORS) and not set(token) <= set("<>") and token not in (">&", "<&", "&>"):
            pipeline.append(words)
            words = []
            if token not in ("|", "|&"):
                yield pipeline
                pipeline = []
        elif token.startswith("#"):
            comment = True
        else:
            words.append(token)


def gh_arguments(words):
    """Return the arguments after the verb when words is a gh post, else None."""
    while words and re.match(r"\w+=", words[0]):
        words = words[1:]
    if not words or words[0] != "gh":
        return None
    words = words[1:]
    while words and words[0].startswith("-"):
        words = words[1 if "=" in words[0] else 2:]
    if len(words) > 1 and words[1] in VERBS.get(words[0], ()):
        return words[2:]
    return None


def flag_values(arguments):
    """Yield (flag, value) for the flags that carry text."""
    i = 0
    while i < len(arguments):
        word = arguments[i]
        flag, sep, value = word.partition("=")
        if flag in TEXT_FLAGS | FILE_FLAGS:
            if not sep:
                i += 1
                value = arguments[i] if i < len(arguments) else ""
            yield flag, value
        elif word[:2] in TEXT_FLAGS | FILE_FLAGS:  # -b'text'
            yield word[:2], word[2:]
        i += 1


def posted_texts(command, cwd):
    tokens, heredocs, documents = split_command(command)
    written = {b for a, b in zip(tokens, tokens[1:]) if a in (">", ">>")}
    moved = False

    def expand(value):
        return PLACEHOLDER.sub(lambda m: heredocs[int(m.group(1))], value)

    for pipeline in split_pipelines(tokens):
        for words in pipeline:
            moved = moved or words[:1] == ["cd"]
            for flag, value in flag_values(gh_arguments(words) or []):
                if flag in TEXT_FLAGS:
                    yield expand(value)
                    continue
                if value == "-":
                    fed = PLACEHOLDER.findall(" ".join(w for c in pipeline for w in c))
                    yield from (heredocs[int(n)] for n in fed if heredocs[int(n)] in documents)
                    continue
                path = os.path.expanduser(value)
                known = os.path.isabs(path) or not moved
                path = os.path.join(cwd, path)
                # A file this command also writes still holds the old text.
                if known and os.path.isfile(path) and value not in written:
                    with open(path, encoding="utf-8") as f:
                        yield f.read()
                else:
                    yield from documents


def findings(text, rules):
    text = text.replace("\\`", "`")
    for ignored in (FENCE, INLINE, QUOTE):
        text = ignored.sub(" ", text)
    for line in text.splitlines():
        for pattern, replacement in rules:
            for match in pattern.finditer(line):
                if line[match.start() - 1:match.start()] == "「" and line[match.end():match.end() + 1] == "」":
                    continue
                excerpt = line[max(0, match.start() - 15):match.end() + 15].strip()
                yield f"- 「{match.group(0)}」→ {replacement}（該当: {excerpt}）"


def main():
    payload = json.load(sys.stdin)
    command = (payload.get("tool_input") or {}).get("command") or ""
    if not re.search(r"\bgh\s", command):
        return
    try:
        rules = load_list()
    except (OSError, ValueError, re.error) as error:
        print(json.dumps({"systemMessage": f"投稿前の語の検査が動いていません（{LIST}: {error}）"}, ensure_ascii=False))
        return
    found = []
    for text in posted_texts(command, payload.get("cwd") or os.getcwd()):
        found += [f for f in findings(text, rules) if f not in found]
    if found:
        reason = (
            "投稿する文に、ユーザーが以前に直すよう求めた言い方があります。文の意味を保って書き直してから投稿してください。\n"
            + "\n".join(found[:20])
            + "\n語そのものを話題にしているときは、バッククォートで囲めば通ります。"
        )
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 - a checker must never break the turn
        pass
