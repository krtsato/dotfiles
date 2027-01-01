#!/usr/bin/env python3
"""Point out wording the user has already rejected, using textlint.

The word list is textlint/wording.yml, shared with the VS Code extension. Only
wording the user has rejected belongs there: a list of everything that might
sound machine-written would flag normal Japanese.

PreToolUse (Bash): refuse a `gh` post that uses it. Posting is refused rather
than reported afterwards, because by then other people can already read it.
  Checked:  gh pr|issue create|edit|comment and gh pr review, in --title, --body
            and --body-file (also -t, -b, -F and the --flag=value forms). For
            stdin, the here-document fed to it is read. When the file is unknown
            or not written yet, the here-documents this command saves are read,
            except scripts (they also hold the wording they remove).
  Passed:   `gh api`, and text that is in neither place. It is not known here.

PostToolUse (Write|Edit): report it in the Markdown just written. After an edit
only the lines that hold the new text are reported, so wording that was already
in the file does not come back on every edit.

textlint leaves out code and quoted blocks, so the wording can be discussed.

When textlint cannot run, one line is shown to the user and the work goes on: a
checker that stops working silently looks the same as one that finds nothing.
Any other failure exits 0. A checker must never break the turn.
"""

import json
import os
import re
import shlex
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.realpath(__file__))
CONFIG = os.environ.get("WORDING_CONFIG") or os.path.join(HERE, "../../textlint/textlintrc.json")
MISE = os.path.expanduser("~/.local/share/mise/installs")
# Called by path: a mise shim fails in a folder whose mise.toml is not trusted.
TEXTLINT = os.environ.get("WORDING_TEXTLINT") or os.path.join(MISE, "npm-textlint/latest/node_modules/.bin/textlint")
# Always checked as well. Finding nothing in it means the list was not applied.
CANARY = "届け先"
VERBS = {"pr": {"create", "edit", "comment", "review"}, "issue": {"create", "edit", "comment"}}
TEXT_FLAGS = {"--title", "-t", "--body", "-b"}
FILE_FLAGS = {"--body-file", "-F"}
OPERATORS = ";&|()<>\n"

HEREDOC = re.compile(r"<<-?[ \t]*(['\"]?)(\w+)\1([^\n]*)\n(.*?)(?:\n[ \t]*\2(?=\s|\)|$)|\Z)", re.S)
INTERPRETER = re.compile(r"\b(python[\d.]*|node|ruby|perl|bash|zsh|sh)\b[^\n;&|]*$")
# A quoted string or an escape (kept), or a comment (dropped).
COMMENT = re.compile(r"""('[^']*'|"(?:\\.|[^"\\])*"|\\.)|(?<!\S)#[^\n]*""", re.S)
# textlint skips the text of an HTML block, such as <summary>.
HTML_TAG = re.compile(r"</?[A-Za-z][^<>\n]*>")
VARIABLE = re.compile(r"\$(?:(\w+)|\{(\w+)\})")
PLACEHOLDER = re.compile(r"HEREDOC_(\d+)_")


class Unavailable(Exception):
    """textlint could not run, or could not read its settings."""


def lint(texts):
    """Return the textlint messages of each text."""
    with tempfile.TemporaryDirectory() as folder:
        names = [f"{n}.md" for n in range(len(texts) + 1)]
        for name, text in zip(names, [*texts, CANARY]):
            with open(os.path.join(folder, name), "w", encoding="utf-8") as f:
                # Same length, so that the columns still match. Spaces would indent.
                f.write(HTML_TAG.sub(lambda m: "." * len(m.group(0)), text))
        env = dict(os.environ, PATH=os.environ.get("PATH", "") + os.pathsep + os.path.join(MISE, "node/latest/bin"))
        try:
            result = subprocess.run(
                [TEXTLINT, "-c", os.path.realpath(CONFIG), "-f", "json", *names],
                cwd=folder, env=env, capture_output=True, text=True, timeout=10,
            )
            reports = json.loads(result.stdout)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise Unavailable(str(error)) from error
        except ValueError as error:
            reason = (result.stderr.strip() or result.stdout.strip() or "no output").splitlines()[0]
            raise Unavailable(reason[:200]) from error
    found = {os.path.basename(report["filePath"]): report["messages"] for report in reports}
    if not found.get(names[-1]):
        raise Unavailable(f"{CANARY} was not found: check textlint/wording.yml")
    return [found.get(name, []) for name in names[:-1]]


def describe(message):
    wording, _, note = message["message"].partition("\n")
    return wording + (f"（{note}）" if note else "")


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

    command = COMMENT.sub(lambda m: m.group(1) or "", HEREDOC.sub(stash, command)).replace("\\\n", " ")
    lexer = shlex.shlex(command, posix=True, punctuation_chars=OPERATORS)
    lexer.whitespace = " \t\r"
    lexer.whitespace_split = True
    lexer.commenters = ""
    return list(lexer), heredocs, documents


def split_pipelines(tokens):
    """Yield pipelines as lists of commands, each a list of tokens."""
    pipeline, words = [], []
    for token in tokens + ["\n"]:
        if set(token) <= set(OPERATORS) and not set(token) <= set("<>") and token not in (">&", "<&", "&>"):
            pipeline.append(words)
            words = []
            if token not in ("|", "|&"):
                yield pipeline
                pipeline = []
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
    pipelines = list(split_pipelines(tokens))
    variables = {}
    written = {b for a, b in zip(tokens, tokens[1:]) if a == ">"}
    appended = {b for a, b in zip(tokens, tokens[1:]) if a == ">>"}

    def expand(value):
        return PLACEHOLDER.sub(lambda m: heredocs[int(m.group(1))], value)

    def documents_in(commands):
        fed = PLACEHOLDER.findall(" ".join(word for words in commands for word in words))
        return [heredocs[int(n)] for n in fed if heredocs[int(n)] in documents]

    def resolve(value):
        return VARIABLE.sub(lambda m: variables.get(m.group(1) or m.group(2), m.group(0)), value)

    def same_file(value, others):
        return os.path.normpath(resolve(value)) in {os.path.normpath(resolve(other)) for other in others}

    def read(value):
        """Return the texts of a file, or the documents saved by this command
        when the file is a variable or is (re)written here."""
        texts = []
        path = os.path.expanduser(resolve(value))
        if os.path.isabs(path) or cwd:
            path = os.path.join(cwd or "/", path)
            if os.path.isfile(path) and not same_file(value, written):
                with open(path, encoding="utf-8") as f:
                    texts.append(f.read())
        if not texts or same_file(value, appended):
            texts += documents_in(c for p in pipelines for c in p if {">", ">>", "tee"} & set(c))
        return texts

    for pipeline in pipelines:
        for position, words in enumerate(pipeline):
            for word in words:
                if not re.match(r"\w+=", word):
                    break
                name, _, value = word.partition("=")
                variables[name] = resolve(value)
            if words[:1] == ["cd"]:
                target = os.path.expanduser(resolve(words[1]) if len(words) > 1 else "~")
                # An unknown folder makes later relative paths unknown too.
                cwd = os.path.join(cwd or "/", target) if cwd or os.path.isabs(target) else None
                if cwd and not os.path.isdir(cwd):
                    cwd = None
            for flag, value in flag_values(gh_arguments(words) or []):
                if flag in TEXT_FLAGS:
                    yield expand(value)
                elif value != "-":
                    yield from read(value)
                elif "<" in words[:-1]:
                    yield from read(words[words.index("<") + 1])
                else:
                    yield from documents_in([words]) or documents_in(pipeline[:position])


def check_post(payload):
    command = (payload.get("tool_input") or {}).get("command") or ""
    if not re.search(r"\bgh\s", command):
        return None
    texts = [text for text in posted_texts(command, payload.get("cwd") or os.getcwd()) if text.strip()]
    if not texts:
        return None
    found = []
    for text, messages in zip(texts, lint(texts)):
        lines = text.split("\n")
        for message in messages:
            line, column = lines[message["line"] - 1], message["column"] - 1
            item = f"- {describe(message)}: {line[max(0, column - 15):column + 20].strip()}"
            if item not in found:
                found.append(item)
    if not found:
        return None
    return {
        "hookEventName": "PreToolUse",
        "permissionDecision": "deny",
        "permissionDecisionReason": (
            "投稿する文に、ユーザーが以前に直すよう求めた言い方があります。文の意味を保って書き直してから投稿してください。\n"
            + "\n".join(found[:20])
            + "\n語そのものを話題にしているときは、バッククォートで囲めば通ります。"
        ),
    }


def new_lines(text, tool_input, patch):
    """Return the line numbers an edit changed, or None for a whole new file."""
    new = tool_input.get("new_string")
    if new is None:
        return None
    if patch:
        lines = set()
        for hunk in patch:
            number = hunk["newStart"]
            for line in hunk["lines"]:
                if line.startswith("+"):
                    lines.add(number)
                number += line[:1] in ("+", " ")
        return lines
    # Without a patch, every line that holds the new text.
    lines, start = set(), text.find(new) if new else -1
    while start >= 0:
        first = text.count("\n", 0, start) + 1
        lines.update(range(first, first + new.count("\n") + 1))
        start = text.find(new, start + len(new))
    return lines


def check_file(payload):
    tool_input = payload.get("tool_input") or {}
    path = tool_input.get("file_path") or ""
    if not path.endswith((".md", ".markdown", ".mdx")) or not os.path.isfile(path):
        return None
    with open(path, encoding="utf-8") as f:
        text = f.read()
    response = payload.get("tool_response")
    lines = new_lines(text, tool_input, response.get("structuredPatch") if isinstance(response, dict) else None)
    if not text.strip() or lines == set():
        return None
    found = [
        f"- {message['line']} 行目: {describe(message)}"
        for message in lint([text])[0]
        if lines is None or message["line"] in lines
    ]
    if not found:
        return None
    return {
        "hookEventName": "PostToolUse",
        "additionalContext": (
            f"[指摘済みの言い方] いま書いた {path} に、ユーザーが以前に直すよう求めた言い方があります。"
            "文の意味を保って書き直してください。元データや、語そのものを話題にしている文は、そのままで構いません。\n"
            + "\n".join(found[:20])
        ),
    }


def main():
    payload = json.load(sys.stdin)
    check = check_file if payload.get("hook_event_name") == "PostToolUse" else check_post
    try:
        output = check(payload)
    except Unavailable as error:
        message = f"指摘済みの言い方の検査が動いていません。`mise install` を試してください（{error}）"
        print(json.dumps({"systemMessage": message}, ensure_ascii=False))
        return
    if output:
        print(json.dumps({"hookSpecificOutput": output}, ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 - a checker must never break the turn
        pass
