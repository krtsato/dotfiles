# dotfiles

シェル・エディタ・Claude Code・Codex の設定の正本。新しい Mac への導入は [macsetup](https://github.com/krtsato/macsetup) が行う。
**公開リポジトリ**なので、認証の値や社内のアドレスは書かない。

| 知りたいこと | 読む場所 |
| --- | --- |
| MCP サーバーを足す・直す | [docs/mcp.md](docs/mcp.md) |
| Claude Code のファイルの置き場と直し方 | [docs/claude-code-files.md](docs/claude-code-files.md) |
| 版上げと runner の保守 | [docs/maintenance.md](docs/maintenance.md) |
| skill を Claude Code と Codex で共有する仕組み | [agent-bridge/README.md](agent-bridge/README.md) |
| Herdr の設定 | [herdr-app/README.md](herdr-app/README.md) |

| 置き場 | 中身 |
| --- | --- |
| `.claude/` | 全プロジェクトに効く指示・設定・skill（`~/.claude` のリンク先） |
| `.codex/` | Codex の設定（`~/.codex` のリンク先） |
| `mcp/` | MCP サーバーの一覧と、書き出す命令 |
| `brewfile.me` | Homebrew で入れる物の正本 |
