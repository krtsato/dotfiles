# 定型保守 — 版上げと runner の手入れ

`~/dev/me` 配下の 14 リポ（Go・Python の 12 リポと、Node の securerc・mdreview）と、それらを動かす自宅 Mac（self-hosted runner）の保守手順。
**版を上げるときに壊れやすい所**と、**揃っていないが揃えてはいけない所**を書く。

実行手順は skill `upgrade-runtimes` にある。**運用に必要な事実（見分け方・手順の元になる
仕組み）は skill の `references/environments.md` にまとめてある。** この文書は**背景と履歴**、
つまり過去に何が起きて何を揃えたかを持つ。

## 最重要 — 自宅 Mac と GitHub の機械を混同しない

見分け方と `actions/setup-python` を足してはいけない理由は `references/environments.md` にある。

自宅 Mac で動くワークフローは **18 本**（tradingview 7 / invest-knowledge 8 / mediable 1 / note 1 / seeking-alpha 1・2026-10-12 時点）。
`watcher`・`mcp-notebooklm`・`mcp-figjam`・`mcp-applemusic` は GitHub の機械だけで動くので、この数に入らない。

**2026-09-06 に 3 リポの定期実行が `actions/setup-python` の追加で止まった。** この経緯が
`references/environments.md` の禁止事項の根拠になっている。

## runner の PATH は登録時の写しで、黙って古くなる

仕組みと直し方は `references/environments.md` にある。

2026-09-07 の実測では **5 台中 3 台**が存在しない `mise/installs/go/1.26.4` を指していた。
直した後は run のログから `/usr/bin/xcrun` の警告が消えることで確認した（実測 4 件 → 0 件）。

## 版が書かれている場所

| 場所 | どのリポ | 備考 |
| --- | --- | --- |
| `go.mod` の `go` | Go 11 リポ | trade-moomoo は Python なので無い |
| `.github/workflows/*.yaml` の `go-version` | Go 11 リポ | 自宅 Mac の runner でも `actions/setup-go` を使う |
| `.github/workflows/*.yaml` の `python-version` | **GitHub の機械のみ** | 自宅 Mac の runner に足さない |
| `.github/workflows/*.yaml` の `uses: <action>@<版>` | 全リポ | `checkout@v7` 等 |
| `golangci-lint-action` の `version` | Go 10 リポ | action の版（`v9`）と lint 本体の版（`v2.15.0`）は別。2026-10-31 に watcher も揃えた（watcher #46）。**例外は mcp-music-knowledge**: 自宅 Mac の runner で PATH の `golangci-lint` を直接呼ぶ（`ci.yaml` の `Lint`）ので、手元に入れた本体の版がそのまま CI の版になる。確かめるのは `golangci-lint version` と、そのリポの `CLAUDE.md` の検証の行の版 |
| `Dockerfile*` の `FROM` | 10 リポ（Go 8・trade-moomoo・mdreview） | **固定の仕方が 2 通り**（下記）。watcher・mcp-notebooklm は配布物を作らないので無い。mcp-applemusic は 2026-11-23 に加えた（mcp-applemusic #8）。mcp-music-knowledge は 2026-11-24 に加えた（mcp-music-knowledge #11） |
| `mise.toml` の `[tools]` | invest-knowledge のみ | 自宅 Mac の版を決める |
| `.golangci.yml` | Go 11 リポ | 全リポでバイト単位に同一（版を書いたコメント行も含む） |

## 揃っていないが、揃えてはいけないもの

**直そうとする前にここを読む。** 一覧と理由（ffmpeg・日本語 OCR・distroless の使い分け）は
`references/environments.md` にある。いずれも理由があって分かれている。

## 揃っていて、揃えてよいもの

| 分かれている所 | 揃えるとどうなるか |
| --- | --- |
| youtube のビルド用イメージが `trixie`（他は `alpine`） | **どちらでも出力は同じ**（`CGO_ENABLED=0` の静的バイナリ）。揃えても壊れないが、得るものも無い |
| Python イメージの固定（trade-moomoo は digest 付き・他はタグのみ） | digest 付きは**同じ物が確実に手に入る**。代わりに版上げのたび digest も張り替える必要がある |

## 揃え終わったもの

| いつ | 何を | 実測 |
| --- | --- | --- |
| 2026-09-07 | **`.golangci.yml` を 6 リポ全部に**（以前は tradingview だけ） | 指摘は 5 リポ合計 **50 件**、すべて `--fix` で直る定型置換。他の linter からの新規指摘は 0 件 |
| 2026-09-20 | **watcher にも lint を**（Go 7 リポ全部が同一設定に） | 初回 **7 件**（`modernize` 3・`staticcheck` 4）。うち 4 件は `--fix`、3 件は大文字始まりのエラー文で手直し |

`modernize` の指摘は挙動を変えない書き換えだけだった（`errors.As` → `errors.AsType`、
`strings.Split` → `strings.SplitSeq`、`if` の大小比較 → `min` / `max` など）。

**`--fix` の後はビルドを通す。** watcher では `sort.Slice` を `slices.Sort` に置き換えた後も
`sort` の import が残り、**そのままではコンパイルできなかった**。

**「揃える」と「厳しくする」は別物**である点に注意する。設定を配るのは後者で、
配った先で新たな指摘が出る。着手前に必ず件数を測る:

```bash
GL="mise x -- golangci-lint"   # the version pinned in ~/dev/me/mise.toml
for r in <repos>; do (cd ~/dev/me/$r && echo "$r: $($GL run --config ~/dev/me/mcp-tradingview/.golangci.yml   --output.text.path stdout 2>/dev/null | grep -cE '\.go:[0-9]+')"); done
```

## 版上げの順番

1. **`go.mod` と `go-version` は同時に**。片方だけ上げると、ビルドは通るのに CI だけ古い版になる
2. **`mise.toml` があるリポは同時に**（invest-knowledge）。runner の実際の版がここで決まる
3. **Dockerfile の `FROM`** も同じ版に。digest 付きは digest も張り替える
4. **runner の `.path`** を確認する（shims が先頭にあれば何もしなくてよい）
5. **自宅 Mac の runner のワークフローを 1 本 dry run** して確かめる

## 版上げ以外の定型保守

| 何を | いつ | どうやって |
| --- | --- | --- |
| 定期実行の失敗と停滞の通知 | 毎日 | `krtsato/watcher` が外から見張り、課題 1 本と Slack に出す。**新しい定期ワークフローを足したら watcher の監視表への追記が要る**（各リポにあった `notify-failures.yaml` と `scripts/health-check*` は削除済み） |
| Docker の掃除 | 毎回の同期で自動 | tradingview の取り込み 3 本が `always()` で prune する。note の同期は 2026-10-20 から Docker を使わない |
| Herdr app の写した部品・取り込んだ Mod・ブラウザ | Herdr の版が上がったとき | `herdr-app/README.md` の「保守」節 |
| 止められた digest の下書き | 失敗を調べるとき | `~/.config/mcp-invest-knowledge/withheld-drafts`（14 日 / 50 件） |

## 関連文書

- `watcher` の `README.md` と `docs/design.md` — 見張りの対象・仕組みと、各リポから外へ移した理由
- `mcp-invest-knowledge/docs/github-actions-pipeline.md` — 自宅 Mac の runner の前提が最も詳しい（`claude` の keychain 認証など）
- `mcp-tradingview/docs/ledger-sync.md` — 台帳同期の設定値
