---
name: analyze-trade-performance
description: >-
  持ち主の売買の成績を、証券会社の約定から計算して保存する。手数料を引いた損益（円）、
  TOPIX・S&P 500 との比較、保有日数別・商品別の勝率、売った後の値動き、含み損益を出し、
  前回の結果と比べる。moomoo に対応済みで、ほかの証券会社は取り込みを足せば同じ計算に入る。
  「取引履歴を分析して」「今年の売買はどうだった」「トータルでいくら勝った」
  「前回と比べて良くなったか」「分析結果を見せて」「SBI の履歴を置いたので分析して」
  のようなリクエストで使用。
  Do NOT use for 技法どおりに売買できたかの振り返り（review-trades-against-techniques を使う）、
  技法そのものの優位性の測定（evaluate-trading-technique-edge を使う）、銘柄の絞り込み、
  発注、税額の計算。
compatibility: Requires local clones of mcp-invest-knowledge and trade-moomoo, Go, Python 3, Docker, and a running OpenD logged in to moomoo for new trades. Read-only toward the broker. Sends only public tickers to Yahoo.
allowed-tools: Bash(sh *), Bash(python3 *), Bash(go *), Bash(ls *), Read, Grep
---

# 売買の成績を測って、保存し、比べる

数え方と保存の形、証券会社の足し方の正本は `~/dev/me/mcp-invest-knowledge/docs/trade-performance.md`。
ここには手順と、伝え方だけを書く。

## CRITICAL: 先に読むこと

- **明細・株数・口座番号をチャットに出さない。** 出してよい金額は合計だけ（持ち主の許可は 2027-01-02）。
- **記録は金額ごと `mcp-invest-knowledge` にコミットする**（持ち主の決定、2027-01-02）。非公開のこのリポジトリだけの例外で、ほかのリポジトリ・PR の本文・issue には金額を書かない。
- **証券会社の書き出し（`raw/`）はコミットしない。** 口座番号や氏名が載る会社がある。
- **証券会社には照会しかしない。** 発注のスクリプトを呼ばない。
- **「数字を信じる前に」の表を最初に読む。** 空でない行は、成績より先に伝える。
- **保有日数の表だけで「長く持てば勝てた」と言わない。** 「売った後の値動き」と一緒に読む。

## 手順

### 1. 測る

```bash
sh ~/.claude/skills/analyze-trade-performance/scripts/analyse.sh 2026-01-01 2026-12-31 "メモ"
```

moomoo の新しい約定と手数料を読み足し、置いてある書き出しを全社分取り込み、計算して保存する。
照会せずに計算だけやり直すときは `SKIP_FETCH=1` を付ける。

`raw/` が無い Mac では、先に約定を読む。**測りたい期間の 1 年前**から読む（買った日が前の年でも損益が出るように）。

```bash
python3 ~/.claude/skills/analyze-trade-performance/scripts/fetch_moomoo.py 2025-01-01
```

実口座を読むので、安全装置に止められることがある。**回り道をせず**、持ち主に `! <コマンド>` での実行を頼む。

### 2. 見返す・比べる

```bash
cd ~/dev/me/mcp-invest-knowledge
go run ./cmd/trade-performance list
go run ./cmd/trade-performance show [<実行>]
go run ./cmd/trade-performance compare [<前> <後>]
```

比べる前に「注意」の行を読む。計算方法の版や証券会社が違う 2 つの合計を、そのまま比べない。

### 3. 伝える

1. 売却済みの損益と、指数ならいくらだったか
2. 保有中の含み損益
3. 損益を最も左右した区分を 2 つまで。売った後の値動きを添える
4. 上位 5 件を除いた損益。**マイナスなら「実力としてプラスとは言い切れない」と書く**
5. 前回があれば、変わった点
6. 数えられなかった取引

### 4. 記録をコミットする

`derived/trade-performance/` に出来た変更を PR にしてマージする。コミットの前に、`raw/` が入っていないことを確かめる。

```bash
cd ~/dev/me/mcp-invest-knowledge
git add derived/trade-performance
git diff --cached --name-only | grep '/raw/' && echo 'NG' || echo 'OK'
```

codex にレビューさせるときは、差分から `derived/trade-performance/` を除く。

## SBI 証券の履歴が置かれたとき

まだ取り込めない。**列の並びを実物で確かめてから**取り込みを書く。

1. 置き場所は `~/Downloads/sbi-trades/`。**中身をチャットに出さず**、列名と行数だけを読む
2. `docs/trade-performance.md` の「証券会社を足す」に従って取り込みを書く
3. 書き出しを、記録の `raw/` の下に作る `sbi` フォルダへ移す。以後は手順 1 が自動で取り込む
4. 信用の損益の合計が、SBI の決済損益の合計と合うことを確かめる。合わなければ使わない
5. 長期保有の銘柄を持ち主に聞き、`labels.json` に足す

## Troubleshooting

| 症状 | 原因と対処 |
| --- | --- |
| `gave no answer` | OpenD が動いていないか、ログインが切れている。持ち主に開いてもらう |
| `was refused by moomoo` | 照会の回数の上限か、口座の権限。30 秒あけてもう一度。続くなら止めて報告する |
| `the fee of an order … is missing` | 手数料の読み取りが途中で止まった。`fetch_moomoo.py` をもう一度動かすと続きから読む |
| `no importer for broker` | `raw/` に、取り込みの無い証券会社のフォルダがある。取り込みを書くか、フォルダを別の場所へ移す |
| `stored fills are not in these files` | 前に取り込んだ書き出しが `raw/` から消えている。戻してからやり直す。取引が本当に取り消されたときだけ `-allow-removal` |
| `another run is using the store` | 別の会話が同じ記録を使っている。終わるのを待つ |
| 買いの記録が無い売りがある | 読み始めより前に買った分。もっと古い開始日で `fetch_moomoo.py` を動かす |
