#!/usr/bin/env python3
"""Approve the servers and trust the places that apply.py writes.

Run this yourself, once per Mac. It answers two safety questions in advance, so
nothing (macsetup, an agent) should run it for you:

  Claude Code  ~/.claude/settings.json  enabledMcpjsonServers
               Servers with these names start without asking, in every project
               whose .mcp.json defines one.
  Codex        ~/.codex/config.toml     projects."<place>".trust_level
               Codex reads .codex/config.toml below a place only when trusted.
               The trust also covers every repository below the place.

Needs Python 3.11+ (tomllib); mise provides it.
"""
import json
import os
import shutil
import sys
import tomllib

HERE = os.path.dirname(os.path.abspath(__file__))
SETTINGS = os.path.expanduser("~/.claude/settings.json")
CODEX = os.path.expanduser("~/.codex/config.toml")


def replace(path, text):
    """Swap in the whole file, so a failed write cannot leave it empty."""
    temporary = f"{path}.tmp-{os.getpid()}"
    shutil.copy(path, temporary)  # keeps the permissions
    with open(temporary, "w", encoding="utf-8") as file:
        file.write(text)
    os.replace(temporary, path)


def main():
    with open(os.path.join(HERE, "servers.json"), encoding="utf-8") as file:
        config = json.load(file)
    names = [name for name, server in config["servers"].items() if server["places"]]

    with open(SETTINGS, encoding="utf-8") as file:
        settings = json.load(file)
    approved = settings.get("enabledMcpjsonServers", [])
    new = [name for name in names if name not in approved]
    if new:
        settings["enabledMcpjsonServers"] = approved + new
        replace(SETTINGS, json.dumps(settings, indent=2, ensure_ascii=False) + "\n")
    print(f"Claude Code: {len(new)} server(s) newly approved, {len(names)} in total")

    with open(CODEX, encoding="utf-8") as file:
        before = text = file.read()
    projects = tomllib.loads(text).get("projects", {})
    for location in config["places"].values():
        path = os.path.expanduser(location)
        if not os.path.isdir(path):
            continue
        if path in projects:
            print(f"Codex: {location} is already {projects[path].get('trust_level')}")
            continue
        text = text.rstrip("\n") + f'\n\n[projects."{path}"]\ntrust_level = "trusted"\n'
        print(f"Codex: {location} trusted")
    tomllib.loads(text)
    if text != before:
        replace(CODEX, text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
