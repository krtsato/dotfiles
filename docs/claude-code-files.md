# Claude Code のファイル — どこに何があり、どう直すか

Claude Code が読み書きするファイルの置き場と役割。**直す前に、そのファイルが本当に読まれているかを確かめる**ための地図。
`~/.claude` は dotfiles の `.claude` へのリンクなので、git で管理するもの（指示・設定）と、Claude Code が自動で作る記録が
同じフォルダに混ざっている。

## 目次

- [置き場の全体像](#置き場の全体像)
- [git で管理するもの — dotfiles の .claude](#git-で管理するもの--dotfiles-の-claude)
- [git で管理しないもの — Claude Code が作る記録](#git-で管理しないもの--claude-code-が作る記録)
- [MCP サーバー — 場所ごとに 1 つの一覧から書き出す](#mcp-サーバー--場所ごとに-1-つの一覧から書き出す)
- [~/.claude.json — 全体の状態](#claudejson--全体の状態)
- [各リポジトリ側のファイル](#各リポジトリ側のファイル)
- [何を直すときにどこを直すか](#何を直すときにどこを直すか)
- [読まれない場所に書かない](#読まれない場所に書かない)
- [片付け](#片付け)

## 置き場の全体像

| 置き場 | git | 中身 |
| --- | --- | --- |
| `~/.claude/`（= dotfiles の `.claude/`） | 一部 | 指示・設定・skill（管理する）と、会話の記録・取得物（管理しない）が同居 |
| `~/.claude.json` | しない | Claude Code の全体の状態と、**MCP サーバーの正本**。認証の値を含む |
| 各リポジトリの `CLAUDE.md`・`AGENTS.md`・`.claude/`・`.mcp.json` | リポジトリごと | そのリポジトリだけに効く指示と設定 |

効き方は種類で違う（Claude Code の公式の説明書 <https://code.claude.com/docs/en/settings>・<https://code.claude.com/docs/en/memory>）。

| 種類 | 効き方 |
| --- | --- |
| 指示（`CLAUDE.md`・`rules/`） | 全体と各リポジトリのものが**全部あわせて**読み込まれる。どちらかが勝つのではない |
| 設定（`settings.json` の項目） | 同じ項目は 手元（`.claude/settings.local.json`）＞ プロジェクト（`.claude/settings.json`）＞ 全体（`~/.claude/settings.json`）の順に勝つ。許可の一覧（`permissions.allow` など）のリストは足し合わされる（`fallbackModel`・`modelPicker` など一部の項目は別の決まり） |
| MCP サーバー | 各リポジトリの `.mcp.json` が全体（`~/.claude.json`）より優先される |

## git で管理するもの — dotfiles の .claude

`.gitignore` で「管理するものだけを列挙し、ほかは無視する」形にしてある。新しく管理したいものは `.gitignore` に足す。

| ファイル・フォルダ | 役割 | いつ読まれるか |
| --- | --- | --- |
| `CLAUDE.md` | 全プロジェクトに効く指示の入口（結論と索引） | **毎回** |
| `AGENTS.md` | `CLAUDE.md` へのリンク。Codex など `AGENTS.md` を読む道具のため | 道具による |
| `rules/` | 常に効く規則（委譲・作業の進め方・git・編集） | **毎回** |
| `docs/` | 根拠・実測・却下した案。エージェントが判断に迷ったときに開く | 必要なときだけ |
| `settings.json` | Claude Code の本体の設定（下表） | **毎回** |
| `hooks/` | `settings.json` の `hooks` から呼ばれるスクリプト（計画の書式の検査、文章の検査） | 該当の操作のたび |
| `agents/` | サブエージェントの定義（`researcher`・`implementer`・`reviewer`） | 呼び出したとき |
| `commands/` | スラッシュコマンド（`/git-commit`） | 呼び出したとき |
| `skills/` | 自作の skill。Codex からは `.codex/skills/<名前>` の相対リンクで同じものを使う | 依頼が合ったとき |

### settings.json の中身

| 項目 | 効くもの |
| --- | --- |
| `permissions` | 確認なしで許す操作（`allow`）と、禁じる操作（`deny`） |
| `hooks` | 決まった時点で自動で走る処理（会話の開始時の注意、ファイルを書いた後の検査、許可待ちと完了の通知） |
| `enabledPlugins`・`extraKnownMarketplaces` | 有効にするプラグインと、その配布元 |
| `env` | Claude Code に渡す環境変数 |
| `model`・`outputStyle`・`statusLine`・`tui`・`autoMode` など | 使うモデル、出力の書き方、状態の表示、画面、自動の許可の判断 |

**MCP サーバーはここに書かない。** `settings.json` の `mcpServers` は Claude Code に読まれない（[読まれない場所に書かない](#読まれない場所に書かない)）。

## git で管理しないもの — Claude Code が作る記録

Claude Code は、決まった置き場を `cleanupPeriodDays`（既定 30 日、`settings.json` では未設定）より古くなったら自動で消す
（<https://code.claude.com/docs/en/claude-directory#cleaned-up-automatically>）。

| ファイル・フォルダ | 中身 | 片付け |
| --- | --- | --- |
| `projects/<作業フォルダ>/*.jsonl` | 会話の記録 | 30 日で自動。ただし Claude Desktop・Cowork で始めた（最後に続けた）会話は既定で期限なし（`desktopSessionCleanupPeriodDays` で期限を付けられる） |
| `projects/<作業フォルダ>/<会話>/subagents/`・`tool-results/` | サブエージェントの記録・大きな取得物 | 30 日で自動（会話の記録と一緒に） |
| `plans/` | 計画のファイル | 30 日で自動 |
| `file-history/` | 編集前の退避（巻き戻し用） | 30 日で自動 |
| `tasks/`・`session-env/`・`shell-snapshots/`・`paste-cache/`・`debug/`・`usage-data/` | 作業の一覧・一時的な状態・大きな貼り付け・記録 | 30 日で自動 |
| `backups/` | `~/.claude.json` の書き換え前の写し | 新しい 5 つと、読めなかった版の写しを残して自動 |
| `projects/<作業フォルダ>/memory/` | 自動の記憶（`MEMORY.md` が索引。毎回先頭 200 行か 25 KB まで読まれる） | 自動では消えない（永続が目的） |
| `jobs/`・`daemon/` | バックグラウンドの会話の状態 | **消さない**（公式が残すよう指定） |
| `sessions/` | 動いている会話の目印 | 会話の終了時に自動 |
| `plugins/` | 取り込んだプラグイン | `claude plugin` に任せる。消さない |
| `history.jsonl`・`stats-cache.json` | 入力した依頼の履歴・使用量の集計 | 自動では消えない |
| `cache/`・`remote-settings*`・`policy-limits*` | Claude Code の内部の写し | 自動で取り直される。触らない |
| `settings.local.json` | 削除済み（中身は退避した `~/.mcp.json` の許可だけだった） | — |

会話の記録は暗号化されていない。道具が読んだ値（`.env` の中身など）もそのまま残る。

## MCP サーバー — 場所ごとに 1 つの一覧から書き出す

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

サーバーを足す・直す・場所を変える手順:

```sh
$EDITOR ~/dev/me/dotfiles/mcp/servers.json
~/dev/me/dotfiles/mcp/apply.py
~/dev/me/dotfiles/mcp/approve.py   # サーバーを足したときだけ
```

- **全体の設定（`~/.claude.json` の `mcpServers`・`~/.codex/config.toml`）には足さない。** Claude Code は全体の設定と場所の設定を足し合わせるので、全体に書くとどこでも起動する。全体に書いて止めておく方法は無い（`disabled` や `enabled` を書いても無視されて起動する。`deniedMcpServers` で拒否すると場所ごとに戻せない）。2026-12-30 までは全体に 28 個あり、会話ごとにコンテナが 10 個起動していた
- `~/.codex/config.toml` に残すのは Codex 自身が管理するもの（`node_repl`・`computer-use`・`cua_repl`）だけ
- 目印のある場所では、Codex はその場所の `AGENTS.md` も下のリポジトリの会話で読む。自動実行で読ませたくないときは `codex exec -c 'project_root_markers=[".git"]'`
- 自動実行の `claude -p` は、承認なしで `.mcp.json` のサーバーを起動する。要らないなら `--strict-mcp-config --mcp-config '{"mcpServers":{}}'` を付ける
- 目印の無いリポジトリでは、Codex は起動したフォルダをルートとみなす。サブフォルダから起動すると、リポジトリ直下の `AGENTS.md` を読まない
- `approve.py` の承認は**名前だけ**で効く。他人のリポジトリの `.mcp.json` に同じ名前（`github` など）があると、確認なしで起動する。知らないリポジトリは、開く前に `.mcp.json` を見る
- 場所を `places` から外す・移すときは、元の場所の `.mcp.json`・`.codex/config.toml`・`.mcp-root` を手で消す（`apply.py` は一覧にある場所しか見ない）。`.mcp-root` が無い場所の 2 つは `apply.py` が書いた物ではないので消さない
- **`claude mcp remove` は、そのサーバーのログインも消す。** 同じ定義が別の場所にあっても消える（2027-01-01 に canva で確認）
- 名前に `.` は使えない（使えるのは英数字・`-`・`_`）
- 認証の値はなるべく書かない。OAuth に対応したサーバーは OAuth にする（例: Stripe は `/mcp` からブラウザでログイン）。GitHub は `gh` のログインから起動のたびに取り出す

## ~/.claude.json — 全体の状態

dotfiles の外にある 1 つのファイル。Claude Code がほぼ毎回書き換える。作業フォルダごとの状態（`projects`。信頼の登録など）と、
Claude Code の内部の状態が入る。**手で書き換えない**（動いている会話も同じファイルに書くため、上書きされることがある）。

## 各リポジトリ側のファイル

| ファイル | 役割 |
| --- | --- |
| `CLAUDE.md` | そのリポジトリの指示。全体の `CLAUDE.md` に重ねて読まれる |
| `AGENTS.md` | Codex など向けの同じ指示。`CLAUDE.md` と同じ中身にする（リンク、または `CLAUDE.md` から `@AGENTS.md` で読み込む） |
| `.claude/settings.json` | そのリポジトリだけの設定。git で共有する |
| `.claude/settings.local.json` | そのリポジトリの、この Mac だけの設定。git で管理しない |
| `.mcp.json` | そのリポジトリだけの MCP サーバー。[場所の設定](#mcp-サーバー--場所ごとに-1-つの一覧から書き出す)に足される。同じ名前ならこちらが優先される |

**ホーム直下に `.mcp.json` を置かない。** ホームの下のすべての会話に効き、場所ごとに分けた意味が無くなる。

## 何を直すときにどこを直すか

| 直したいこと | 直す場所 | 直し方 |
| --- | --- | --- |
| 全プロジェクトへの指示 | `CLAUDE.md`・`rules/` | dotfiles の PR |
| 許可・自動の処理・プラグイン・モデル | `settings.json` | dotfiles の PR |
| あるリポジトリで自分だけ変えたいこと | そのリポジトリの `.claude/settings.local.json` | 手で直す（git 管理外） |
| ある場所の MCP サーバー（Claude Code・Codex とも） | `mcp/servers.json` | dotfiles の PR。`mcp/apply.py` を流す |
| あるリポジトリだけの MCP サーバー | そのリポジトリの `.mcp.json` | そのリポジトリの PR |
| skill | `skills/<名前>/`（Codex でも使うなら `.codex/skills/` にリンクを足す） | dotfiles の PR |

## 読まれない場所に書かない

書いても効かない場所に書くと、何も起きないので気づけない。直した後は、**実際に効いているか**を確かめる。

| 確かめたいこと | 確かめ方 |
| --- | --- |
| MCP サーバーがどこから読まれているか | `claude mcp get <名前>` の `Scope:` の行（`User config`＝全体、`Project config`＝`.mcp.json`） |
| 書き出した設定が一覧とずれていないか | `~/dev/me/dotfiles/mcp/apply.py --check` |
| 一覧と接続の状態 | `claude mcp list` |

実例（2026-10-31）: `settings.json` に MCP サーバーを 20 個書いていたが、1 つも読まれていなかった。実際に効いていたのは、
dotfiles のリンクのはずがいつの間にか普通のファイルになっていた `~/.mcp.json` だった。

## 片付け

| 対象 | 使うもの |
| --- | --- |
| 会話の記録・計画・退避・取得物など | 不要（30 日で自動。期間は `settings.json` の `cleanupPeriodDays`） |
| あるプロジェクトの記録をまとめて消す | `claude purge <作業フォルダ> --dry-run` で確かめてから `claude purge <作業フォルダ>` |
| uv・mise・npx・Xcode・runner・Docker・VS Code などの取り直せる置き場 | skill `prune-dev-caches` |

skill `prune-agent-storage` は、自動の片付けが取りこぼしたものだけを片付ける。会話の記録が無い会話の退避（`file-history/`）・サブエージェントの記録・取得物が対象で、続いている会話のものには触れない（巻き戻しに要る）。あわせて、`cleanupPeriodDays` より古い会話の記録が残っていれば、自動の片付けが止まっている合図として警告する（`/status` で確かめる）。
