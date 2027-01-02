# MCP サーバー — 場所ごとに 1 つの一覧から書き出す

Claude Code と Codex が起動する MCP サーバーを、作業する場所ごとに分ける仕組み。

**直すのは `mcp/servers.json` だけ。** Claude Code と Codex の設定は、ここから書き出す。

| ファイル | 役割 |
| --- | --- |
| `mcp/servers.json` | **正本**。サーバーの定義と、使う場所（`places`）。使わなくなったサーバーは `places` を空にして残す |
| `~/.config/mcp-servers/values.json` | 公開できない値（認証の値・社内のアドレス）。`servers.json` から `${名前}` で参照する。git の外に置き、macsetup の `make secrets-*` で運ぶ |
| `mcp/apply.py` | 各場所へ書き出す。`--check` は書かずに、ずれがあれば終了コード 1 |
| `mcp/approve.py` | Claude Code の承認と Codex の信頼を登録する。**人が流す**（Mac ごとに 1 回と、サーバーを足したとき） |

書き出す物は場所ごとに 3 つ。どれも手で直さない。

| 書き出す物 | 読むもの |
| --- | --- |
| `.mcp.json` | Claude Code。下にある全リポジトリにも効く（git の境目を越えて親をたどる） |
| `.codex/config.toml` | Codex。`config.toml` の `project_root_markers` が `.mcp-root` を指すので、下のリポジトリにも効く |
| `.mcp-root` | 場所の目印。この目印が無い所にある `.mcp.json` などは、他人の物とみなして上書きしない |

## 足す・直す・場所を変える

```sh
$EDITOR ~/dev/me/dotfiles/mcp/servers.json
~/dev/me/dotfiles/mcp/apply.py
~/dev/me/dotfiles/mcp/approve.py   # サーバーを足したときだけ
```

Codex だけに要る項目は、サーバーの定義の `codex` に書く（Claude Code には書き出さない）。例: `mfc_ca` の `oauth_resource` と `scopes`。公式の手順が指定していて、`scopes` が無いと Codex が関係のない権限まで要求し、ログインに失敗することがある。

## 書かない場所

- **全体の設定（`~/.claude.json` の `mcpServers`・`~/.codex/config.toml`）には足さない。** Claude Code は全体の設定と場所の設定を足し合わせるので、全体に書くとどこでも起動する。全体に書いて止めておく方法は無い（`disabled` や `enabled` を書いても無視されて起動する。`deniedMcpServers` で拒否すると場所ごとに戻せない）。2026-12-30 までは全体に 28 個あり、会話ごとにコンテナが 10 個起動していた
- `~/.codex/config.toml` に残すのは Codex 自身が管理するもの（`node_repl`・`computer-use`・`cua_repl`）だけ
- 認証の値はなるべく書かない。OAuth に対応したサーバーは OAuth にする（例: Stripe は `/mcp` からブラウザでログイン）。GitHub は `gh` のログインから起動のたびに取り出す

## 気をつけること

- `approve.py` の承認は**名前だけ**で効く。他人のリポジトリの `.mcp.json` に同じ名前（`github` など）があると、確認なしで起動する。知らないリポジトリは、開く前に `.mcp.json` を見る
- 場所を `places` から外す・移すときは、元の場所の `.mcp.json`・`.codex/config.toml`・`.mcp-root` を手で消す（`apply.py` は一覧にある場所しか見ない）。`.mcp-root` が無い場所の 2 つは `apply.py` が書いた物ではないので消さない
- **`claude mcp remove` は、そのサーバーのログインも消す。** 同じ定義が別の場所にあっても消える（2027-01-01 に canva で確認）
- `aws-mcp` は AWS の API を呼ぶサーバー（AWS MCP Server）。開発が終わる aws-api の後継。中継のイメージは版を固定し、`--pull=always` は付けない（`public.ecr.aws` への Docker のログインが期限切れだと、起動のたびに取り直しで失敗する。直すには `docker logout public.ecr.aws`）
- 名前に `.` は使えない（使えるのは英数字・`-`・`_`）

## 自動実行と Codex のルート

- 目印のある場所では、Codex はその場所の `AGENTS.md` も下のリポジトリの会話で読む。自動実行で読ませたくないときは `codex exec -c 'project_root_markers=[".git"]'`
- 自動実行の `claude -p` は、承認なしで `.mcp.json` のサーバーを起動する。要らないなら `--strict-mcp-config --mcp-config '{"mcpServers":{}}'` を付ける
- 目印の無いリポジトリでは、Codex は起動したフォルダをルートとみなす。サブフォルダから起動すると、リポジトリ直下の `AGENTS.md` を読まない
