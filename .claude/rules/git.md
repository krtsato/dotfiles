# Git と GitHub

## ブランチと push

- **ブランチ作成前**と **push 前**に、既定ブランチを検出して `git fetch --all` と rebase で最新化する
- 既定ブランチにいるなら、`git fetch origin` と `git status` で遅れを確認し、遅れていたらユーザーに警告する

## コミットメッセージ

Conventional Commits に従う。

```text
<type>(<scope>): <description>
```

- 例: `feat(auth): add login validation`
- `type` は `feat` / `fix` / `docs` / `style` / `refactor` / `perf` / `test` / `build` / `ci` / `chore`
- 破壊的変更は `!` を付ける（例: `feat!: remove deprecated API`）
- **コミット単位で issue 番号に紐づけない。** issue 番号は Pull Request に紐づける

## 番号の書き方

**PR と issue の番号には必ずリポジトリ名を添える**（`mcp-tradingview #398`）。
チャット、PR 本文、issue、記憶のすべてで。番号だけでは、横断で作業しているリポジトリの
どれを指すか読み手に分からない。

## Pull Request

- リポジトリに `PULL_REQUEST_TEMPLATE.md` があれば、その内容に従う
- タイトルは英語で、コミットメッセージと同じ形式。**本文は日本語**
- issue 番号を関連付ける。対応する issue が無い場合は本文に `N/A` と書く
- 指定が無ければ **draft** で作成する
- **GitHub Copilot をレビュワーに追加するのは、オーナーが `awa` のリポジトリだけ。** それ以外のリポジトリでは、リポジトリの規約に Copilot への依頼が書かれていても依頼しない。Enterprise の共有枠なので、使いすぎると他の人が使えなくなる
- **1 つの PR は 1 つの目的に絞る**
- 本文の Reference 欄に**課題の URL** を書く。**マージで自動的に閉じない書き方**にする

### 本文の書き方

| 決まり | |
| --- | --- |
| 構成 | **結論を先に、詳細は後**。題と本文はシンプルに保つ |
| 視覚要素 | 太字・表・箇条書き・コードブロックを使い分ける |
| 見出し | `##` に `（）` を**使わない**。修飾は ` — ` |
| 実装の細部 | `<details><summary>詳細</summary></details>` で折りたたむ |

### レビュー

**PR を作った後と、PR にコミットを追加したときは、手元の codex CLI にレビューさせる。** どのリポジトリでも行う。PR の差分を下の命令に標準入力で渡す。
`origin/main...HEAD` はコミット済みの差分だけを見るので、未コミットのまま渡すと空のレビューになる。
出力は `tail` で受ける（結論は末尾に出る。`head` だと途中で切れる）。
指摘はマージ前に 1 件ずつ仕分ける。対応しない指摘は、根拠を PR のコメントに残す。

```sh
git diff origin/main...HEAD | codex exec --ephemeral -s read-only -c approval_policy=never "この差分をレビューしてください" | tail -n 100
```

- **会話の履歴は既定で残さない**（`--ephemeral`）。ユーザーが「履歴を残して」と頼んだとき、後で `codex exec resume` で議論を続けるとき、迷ったときは外す。後からは残せないので実行前に決め、外したら理由・会話の番号（`session id`）・再開の命令を報告する
- **2 回目以降は、前回の指摘と対応（直した・見送った理由）を依頼文に書く。** 毎回まっさらな状態で始まる

## マージの後

マージされたら、誰がマージしても、**聞かずに local cleanup まで続ける**。枝は PR が `MERGED` なのを確かめてから消す。
未コミットの変更がある worktree と、開いている PR の枝は残して報告する。

## GitHub の操作

`gh` CLI を使う。GitHub MCP tool は、`gh` に同等のコマンドが無い操作のときだけ使う。
