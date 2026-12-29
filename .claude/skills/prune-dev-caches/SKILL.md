---
name: prune-dev-caches
description: >-
  開発用の Mac で、使うたびに増えて誰も片付けない**取り直せる置き場**を片付ける。
  対象は uv の cache（`uv cache clean`）、mise の不要な版（`mise prune`）、npx の取得物、
  npm の取得の cache、Xcode の DerivedData、iOS の端末ごとの古い DeviceSupport、goimports の索引、
  GitHub Actions の自宅 Mac の runner に残る古い本体・更新用の写し・使っていない Go、
  どこにも書かれていない Docker の土台イメージ、イメージの層になっていない Docker のビルドの cache、
  Chrome の cache、mise が展開した古い版の残り、並列テストが作ったシミュレーターの複製、実機への差分インストール用の写し、
  使う道具が無くなったテスト用ブラウザ（Puppeteer・Playwright）、VS Code の表示用の cache、適用済みのアプリの更新ファイル、
  Homebrew の古い版と取得物（`brew cleanup --prune=all`）の 18 種と、警告だけの Go のビルドの cache（合わせて 19 項目）。既定は一覧と大きさを出すだけで、`--apply` のときだけ消す。
  使用中のものは種類ごとに確かめて残す（Chrome は終了していなければ飛ばし、自分では終了させない）。
  Go のビルドの cache は**大きさを測って 10 GB を超えたら警告するだけ**で、消さない。
  "キャッシュを掃除して" / "ディスクを空けたい" / "定期の片付け" / "uv cache を消して" /
  "runner が太っている" / "DerivedData を消して" / "Chrome のキャッシュを消して" / "brew cleanup して" /
  "ディスクが逼迫している" のようなリクエストや、月 1 回の保守で使用。
  Do NOT use for: `~/.claude` の片付け（prune-agent-storage を使う）、Homebrew の
  formula を消す・版を戻す作業、Go のモジュールの cache、Chrome の履歴・cookie・ログイン情報の削除、
  会話の記録（Claude・Codex）の削除、版を上げる作業（upgrade-runtimes を使う）。
compatibility: >-
  macOS（`/bin/bash` 3.2、BSD の `find`・`df`・`stat`）。`jq`、`gh`（認証済み）、`lsof`、
  `uv`、`mise`、`npm`、`docker`、`brew`、`rg`、`xcrun`、`unzip` を使う。Docker の判定は upgrade-runtimes の
  `scripts/find-unused-base-images.sh` を呼ぶ。runner の作業フォルダは `~/dev/me/<repo>/actions-runners`
  （`DEV_ROOT` で変えられる）。
allowed-tools: Bash(~/.claude/skills/prune-dev-caches/scripts/prune-dev-caches.sh:*), Bash(bash:*), Bash(df:*), Bash(du:*)
---

# 開発用の置き場を片付ける

スクリプト 1 本を、まず**見るだけ**で流し、確かめてから `--apply` で消す。19 項目それぞれの「使用中」の確かめ方は
スクリプトが持ち、疑わしい種類は消さずに `skip:` で理由を出す。種類ごとの細則は [種類ごとの決まり](#種類ごとの決まり)、
試験の場面は [references/evaluations.md](references/evaluations.md)。

## 目次

- [前提](#前提)
- [注意 — 消す前に必ず確かめること](#注意--消す前に必ず確かめること)
- [手順](#手順)
- [種類ごとの決まり](#種類ごとの決まり)
- [対象にしないと決めたもの](#対象にしないと決めたもの)
- [使用例](#使用例)
- [実行チェックリスト](#実行チェックリスト)
- [完了の基準](#完了の基準)

## 前提

| 必要なもの | 確かめ方 |
| --- | --- |
| `jq`・`lsof`・`uv`・`mise`・`npm`・`docker`・`brew`・`rg`・`xcrun`・`unzip` | `command -v jq lsof uv mise npm docker brew rg xcrun unzip` |
| `gh` の認証（runner の待機中を GitHub に問い合わせる） | `gh auth status` |
| upgrade-runtimes の `scripts/find-unused-base-images.sh`（Docker の判定） | `test -x ~/.claude/skills/upgrade-runtimes/scripts/find-unused-base-images.sh` |

## 注意 — 消す前に必ず確かめること

| 状況 | 起きること | 対処 |
| --- | --- | --- |
| uv の鍵を誰かが持っている | `uv cache clean` が待ちで失敗する | スクリプトが**鍵を持つ会話のフォルダと端末**を出す。uvx で起動する MCP サーバーは会話の間ずっと鍵を持つので、その会話を閉じてから流し直す |
| Xcode か xcodebuild が動いている | 使用中の DerivedData・DeviceSupport を消す | スクリプトが Xcode の 4 種（DerivedData・DeviceSupport・シミュレーターの複製・差分インストール用の写し）を飛ばす。閉じてから流し直す |
| npm の処理が動いている（取得物を起動し終えた `npm exec`・`npm x` を除く） | 使用中の cache を消してその処理が壊れる | スクリプトが npm 分を飛ばし、そのコマンドを出す。命令の種類は列挙せず、npm なら何でも止める。例外の `npm exec` は、npx の置き場（`_npx/<番号>/node_modules/.bin/`）のプログラムを子として起動済みのもの（会話の間ずっと動く npx の MCP サーバー）だけ。取得中に動く git などの子は印にならない。状態行などの短い `npm exec` に当たったら数秒後に流し直す |
| gopls か goimports が動いている | 書き込み中の索引を消す | スクリプトが goimports 分を飛ばす。エディタを閉じてから流し直す |
| `docker build` が動いている | 組み立て中の cache を消す | スクリプトがビルドの cache 分を飛ばす |
| brew が動いている（更新中のシェルの段階を含む）、消す予定の古い版を動いているプログラムが開いている、または別のユーザー（`sudo brew services` など）が Homebrew のプログラムを動かしている | 実行中の brew と競合する／使用中の古い版を消す | スクリプトが Homebrew 分を飛ばし、理由を出す。別のユーザーのプログラムは `lsof` から見えないので、古い版があるときは確かめられないものとして止める。そのプログラムを新しい版で起動し直してから流し直す |
| Homebrew の外のプログラムを別のユーザーが動かし、古い版のライブラリを読み込んでいる（root の httpd が古い PHP を読む など） | 使用中の古い版を消す。管理者権限なしでは見えない | スクリプトは見分けられない。見るだけの一覧に出た `old version` を示し、そうした使い方が無いことを確かめてから `--apply` する |
| 古い iOS のクラッシュの記録をまだ読み解く必要がある | 古い版の DeviceSupport は取り戻せない | 見るだけの一覧に出た版を示し、消してよいかを聞く。要るなら `--only` から `devicesupport` を外す |
| Chrome が動いている | 使用中の cache を消す | スクリプトが Chrome 分を飛ばす。**ユーザーの了承を得てから** `osascript -e 'tell application "Google Chrome" to quit'` で通常の終了をさせ（強制終了しない。タブの記録が書き終わる）、流し直した後に `open -a "Google Chrome"` で起動し直す |
| VS Code が動いている、または更新ファイルのアプリが動いている | 書き込み中の cache・更新ファイルを消す | スクリプトがその分を飛ばす。Chrome と同じく、**ユーザーの了承を得てから**通常の終了をさせて流し直す |
| アプリの更新がまだ適用されていない | 取得済みの更新を捨てる | スクリプトが取得物の中の版と入っている版を比べ、新しければ `kept:` と出して残す。アプリを開いて更新すれば、次の回に消える |
| runner が job を実行中（待機中でない）、または夜間の時間帯 | 実行中の job を壊す | スクリプトが runner 分を飛ばす。昼間に流し直す |
| Docker の判定が `check-by-eye` か失敗 | 使用中の土台を消す | スクリプトが Docker 分を消さない。出た `FROM` を読んでから手で消す |

どれかを飛ばした回は**終了コード 1** で終わる。飛ばした理由は出力の `skip:` の行にある。

## 手順

1. **見るだけで流す。** 何がどれだけ消えるかを確かめる。

   ```bash
   bash ~/.claude/skills/prune-dev-caches/scripts/prune-dev-caches.sh
   ```

2. **`skip:` を読む。** 上の表の対処をしてから、同じコマンドを流し直す。消すものが無い種類は `nothing to prune` か `0 of N` と出る。

3. **消す。** 種類を絞るときは `--only` を付ける。

   ```bash
   bash ~/.claude/skills/prune-dev-caches/scripts/prune-dev-caches.sh --apply
   bash ~/.claude/skills/prune-dev-caches/scripts/prune-dev-caches.sh --only uv,npx --apply
   ```

4. **確かめる。** 見るだけで流し直し、消した種類が `0 of N`（または `nothing to prune`）になったこと、
   runner を触った回は全台が待機中（online・busy=false）に戻ったことを見る。

   ```bash
   bash ~/.claude/skills/prune-dev-caches/scripts/prune-dev-caches.sh
   gh api repos/<owner>/<repo>/actions/runners --jq '.runners[] | "\(.name) \(.status) busy=\(.busy)"'
   ```

5. **報告する。** 種類ごとの `freed`（空いた量）と、飛ばした種類とその理由を伝える。
   `freed` はふだん `df` の前後の差だが、Docker の 2 種（土台のイメージ・ビルドの cache）だけは `docker system df` の前後の差を
   `(as Docker reports)` を付けて出す。消えるのは Docker の仮想マシンの中で、手元のディスクの空きにはすぐ表れないため（`df` で測ると 0 になる）。
   `warn:` の行が出ていれば、Go のビルドの cache の大きさと消すコマンドを添え、消すかどうかを聞く。

## 種類ごとの決まり

| 種類 | 消すもの | 残すもの | 決まりの根拠 |
| --- | --- | --- | --- |
| uv | cache 全部 | なし（次に使うとき取り直す） | 鍵が外れていれば全消しが最も単純。日付で選ぶ公式の手段は無い |
| mise | `mise ls --prunable` に出る版 | 設定が求める版 | mise 自身の判定に従う |
| npx | 30 日触っていない取得物 | 実行中のプロセスの引数に出る取得物 | 30 日は月 1 回の保守の間隔。使い続けているものは日付が新しく残る |
| npm | 取得の cache（`~/.npm/_cacache`）全部を `npm cache clean --force` で | なし（次の取得で取り直す） | 中身は取得物の写しだけ。npx の取得物（`_npx`）は別の置き場で、上の行が扱う |
| Xcode | 30 日触っていない DerivedData | それ以外 | 同上。消すと次の組み立てが 1 回遅くなるだけ |
| DeviceSupport | 名前が `<機種> <版> (<build>)` の形のうち、機種ごとに最新の iOS より古い版 | 機種ごとの最新の版（build 違いも全部）、形の違う名前（機種名の無い古い形など） | 中身はその iOS の記号表で、1 版あたり数 GB。最新の版は端末をつなげば写し直せるが、**古い版は端末を上げた後は戻らない**。要るのは古い iOS で起きたクラッシュの記録を読み解くときだけ（2026-11-24 に了承を得て 2 版を消した） |
| goimports | 索引（`~/Library/Caches/goimports`）全部 | なし | エディタが必要なときに作り直す |
| runner | リンクが指していない古い `bin.*`・`externals.*`、`_work/_update`、ワークフローの `go-version` に無い Go | 使用中の版、`go-version` の版 | 一度も自分で版を上げていない runner は `bin`・`externals` がリンクでなく本物のフォルダで、古い版が無いので本体側は何も消さない。`go-version` に `1.27` のような省略・matrix・`go-version-file` があると要る版が決まらないので Go を残す。夜間（01:30〜09:30）は自動の job が走るので触らない |
| Docker | `find-unused-base-images.sh` が `unused` とした土台 | `used`・`held`、コンテナが使う土台 | 判定の中身は upgrade-runtimes の `references/docker-images.md` |
| ビルドの cache | `docker builder prune -f` が消す分。イメージの層になっていない cache で、多段の組み立ての途中段階や `RUN --mount=type=cache` の取得物を含む | 今あるイメージの層（`--all` を付けないので内部用のイメージも残る） | 消えたものは Dockerfile から作り直せる。代わりに、途中段階を使うイメージの次の組み立ては 1 回遅くなる。2026-11-24 は 4.8 GB が 2.2 GB に減った |
| Chrome | `~/Library/Caches/Google/Chrome` の中身全部 | 履歴・cookie・ログイン情報（`Application Support` 側にあり触らない） | 閲覧するたびに増え、2026-11-24 は 9.3 GB あった。消すとサイトの初回表示が 1 回遅くなるだけ |
| mise の展開物（`misetar`） | `http-tarballs` のうち、`installs` のどのリンクも指さず、30 日触っていないもの | リンクが指すもの | `mise prune` は `installs` しか見ないので、版を消しても展開した中身が残る（2026-12-30 は Flutter 3 版で 11.9 GB） |
| シミュレーターの複製（`xctest`） | `xcrun simctl --set testing delete all` が消す分 | ふだん使うシミュレーターと iOS 本体（別の置き場） | 並列テストのたびに作られ、残る。次のテストで作り直される。1 台でも動いていれば消さない。中身の無い抜け殻のフォルダ（0 MB）は残る |
| 差分インストール用の写し（`appdelta`） | 30 日触っていない版ごとの写し | 最近の写し | 次に実機へ入れるとき、差分でなく全体を 1 回送るだけ |
| テスト用ブラウザ（`browsers`） | Puppeteer: 見つかったどの `puppeteer-core` の `revisions.js` にも名前が無く、30 日触っていない版と、展開が終わらなかった zip。Playwright: `.links` が指す場所が**すべて**消えているときの置き場全部 | 名前のある版、`.links` の 1 つでも生きているときの Playwright 全部 | 消しすぎても使うときに取り直せる。探す範囲は npx の置き場・`~/dev`・`~/go/src`・`~/.local/share`・Homebrew の npm の置き場 |
| VS Code（`vscode`） | `WebStorage/*/CacheStorage`（Insiders も） | 設定・編集の履歴・拡張機能のデータ、`WebStorage` の残り | 画面に出した手元のファイルや画像の写し。2026-12-30 は 9.1 GB で、大半が 10 か月以上前のもの |
| アプリの更新ファイル（`updaters`） | `*-updater` と `*.ShipIt/update.*` のうち、中のアプリの版が入っている版以下のもの | 適用待ちの更新、`/Applications` のアプリと識別子が合わないもの | 適用した後も取得物が残る。日付では適用待ちと区別できないので版で比べる |
| Homebrew | `HOMEBREW_NO_AUTOREMOVE=1 brew cleanup --prune=all` が消す分。入れ替わった古い版、取得物（今入っている版の分も）、古いログ | 今入っている版、固定（`brew pin`）した formula、どこからも使われていない依存（既定の `autoremove` はアンインストールなので止める） | 何も付けない `brew cleanup` は 120 日以内の取得物を残すので減りきらない（2026-11-24 に 2.3 GB 消した翌日も 3.8 GB 残った）。取得物は入れ直すときに取り直すだけ |
| Go のビルドの cache | **なし（警告だけ）**。`GO_CACHE_WARN_GB`（既定 10）を超えると `warn:` と消すコマンドを出す | 全部 | Go は 5 日使われなかったものしか消さないので、毎日ビルドすると減らない（2026-11-14 に 31 GB でディスクの空きが 3 GB まで減った）。ビルドの最中に消すとそのビルドが壊れるため、`go build`・`go test` が走っておらず runner が全台待機中のときに、人が `go clean -cache` を流す |

## 対象にしないと決めたもの

2026-12-30 に調べて外した。挙がったら、同じ調査を繰り返さずこの表を読む。

| 置き場 | 外した理由 |
| --- | --- |
| Go のモジュールの cache（`~/go/pkg/mod`） | 古い版だけを消す公式の手段が無い。`go clean -modcache` は全消しで、会社の非公開の部品まで取り直しになる |
| Slack・Discord・Notion などの cache | 毎回アプリの終了が要り、使えばすぐ戻る |
| iOS のシミュレーター本体・Claude デスクトップの仮想マシン・使っていないアプリのデータ | 要るかどうかは持ち主にしか決められない。大きさを示して聞く |
| `~/Library/Logs`・runner の `_diag` | 合わせて 300 MB ほどで、不具合の調査に使う |

## 使用例

| 入力 | 期待する出力 |
| --- | --- |
| 「キャッシュを掃除して」 | 見るだけで流し、種類ごとの件数と大きさ、`skip:` の理由を表で示す。消すかどうかを聞いてから `--apply` |
| 「uv cache を消して」（AWS の MCP を積んだ会話が開いている） | `skip: the cache is locked by:` と、鍵を持つ会話（例: `Claude Code in /Users/me/dev/me (ttys001)`）を示し、閉じてから流し直すよう伝える |
| 「runner の残骸を消して」（昼間・全台待機中） | `--only runner --apply` で台ごとの `freed` を示し、全台が待機中に戻ったことを確かめる |
| 「Chrome のキャッシュを消して」（Chrome が起動中） | `skip: Chrome is running` を受けて、終了させてよいか聞く。了承後に通常の終了 → `--only chrome --apply` → 起動し直し、空いた量と「タブは履歴から戻せる」ことを伝える |

## 実行チェックリスト

- [ ] 見るだけで流し、種類ごとの件数と大きさを確かめた
- [ ] `skip:` の行を読み、対処した（または飛ばしたまま報告する）
- [ ] `--apply` で消した（種類を絞るなら `--only`）
- [ ] 見るだけで流し直し、消した種類が 0 件になった
- [ ] runner を触った回は、全台が待機中に戻った
- [ ] Chrome を終了させた回は、起動し直した
- [ ] 種類ごとの空いた量と、飛ばした理由を報告した

## 完了の基準

- 消した種類が、流し直した一覧で 0 件（`0 of N` か `nothing to prune`）
- 飛ばした種類があれば、その理由と対処が報告に入っている
- runner を触った回は、全台が待機中に戻っている
- Chrome を終了させた回は、起動し直している

試験の場面は [references/evaluations.md](references/evaluations.md)。
