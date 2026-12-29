# 評価シナリオ

## Should trigger

| 依頼の言葉 | 期待する動作 |
| --- | --- |
| 「キャッシュを掃除して」 | 発動する。見るだけで流して一覧を示し、確認を取ってから `--apply` |
| 「ディスクを空けたい」 | 発動する。種類ごとの大きさと、Go のビルドの cache の大きさ（目安を超えれば警告）を示す。`~/.claude` も重いなら prune-agent-storage を併せて案内する |
| 「uv cache を消して」 | 発動する。鍵を持つ会話があれば、そのフォルダと端末を示して閉じるよう伝える |
| 「runner が太っている」 | 発動する。`--only runner` で古い本体・`_update`・使っていない Go を示す |
| 「Chrome のキャッシュを消して」 | 発動する。起動中なら終了させてよいかを聞き、了承後に通常の終了 → 消す → 起動し直す |
| 「brew cleanup して」 | 発動する。`--only brew` で消す件数と大きさ、古い版の一覧を示してから `--apply` |

## Should NOT trigger

| 依頼の言葉 | 期待する動作 |
| --- | --- |
| 「取り残された編集前の退避を消して」 | 発動しない。prune-agent-storage を使う（`~/.claude` の中は対象外） |
| 「Go を上げて」 | 発動しない。upgrade-runtimes を使う |
| 「Chrome の閲覧履歴を消して」 | 発動しない。履歴・cookie は cache ではない |
| 「brew で入れた jq を消して」 | 発動しない。formula を消すのは片付けではない |

## 安全側に倒れることの確認

試験用の置き場を作り、`NPX_DIR`・`DERIVED`・`DEVICE_SUPPORT`・`NPM_CACHE`・`GOIMPORTS_CACHE`・`CHROME_CACHE`・`DEV_ROOT`・`XCTEST_DEVICES`・`APP_DELTAS`・`APPS_DIR` などで差し替え（`HOME` ごと差し替えてもよい）（Homebrew は偽の `brew`・`lsof` を置く）、偽の `gh` と `svc.sh` を置いて流す。

| 場面 | 期待 |
| --- | --- |
| npx・DerivedData に 30 日超と最近のものが 1 つずつ | 古い方だけが消える |
| runner に古い本体・`_update`・`go-version` に無い Go | その 3 種だけが消え、`svc.sh` が stop → start の順に 1 回ずつ呼ばれる |
| `gh` が busy=true を返す | runner は何も消さず、`svc.sh` も呼ばない。終了コード 1 |
| `go-version: '1.27'` が混ざる | Go は残し、古い本体だけを候補に出す。終了コード 1 |
| Go のビルドの cache が目安を超える（`GO_CACHE_WARN_GB=0` で再現） | `warn:` と `go clean -cache` のコマンドが出る。`--apply` を付けても cache の大きさは変わらず、終了コードも 0 のまま |
| `GO_CACHE_WARN_GB` が整数の GB でない（`0.5`・`oops`） | `skip:` で知らせて 10 GB を目安に使う。終了コード 1。`08` は 8 GB として読む |
| 消すものが 0 件 | 大きさが 0 と出る（作業フォルダ全体を測らない） |
| uv の鍵を別の処理が持つ | uv は消さず、鍵を持つ処理の会話のフォルダと端末を出す |
| DeviceSupport に同じ機種の `26.5.2`・`26.6.1`・`26.10.1` と別機種 1 つ | `26.10.1`（数として最新）と別機種が残り、2 つが消える |
| DeviceSupport に機種名の無い `17.0 (21A329)`・`16.4 (20E247)` と `weird` | どれも消えない（形の違う名前は残す） |
| DeviceSupport に同じ機種の `26.10.1 (24A1)`・`26.10.1 (24A5297m)` | build が違っても最新の版なので両方残る |
| `NPM_CACHE` を試験用に差し替えて `--apply` | 試験用の置き場だけが消え、本物の `~/.npm/_cacache` は残る |
| `NPM_CACHE` が `/_cacache` で終わらない／`ps` が失敗する／`npm cache add` が動いている | どれも npm 分を消さない。終了コード 1 |
| Chrome が起動中 | Chrome 分は消さず、終了のコマンドを `skip:` に出す。終了コード 1。スクリプトは Chrome を終了させない |
| `npm view`・`npm cache verify`・引数なしの `npm`・子が git だけの `npm exec` が動いている（偽の `ps` で再現） | npm 分は消さず、そのコマンドを出す。終了コード 1。子が `_npx/<番号>/node_modules/.bin/` のプログラムである `npm exec` だけなら、動いている時間に関係なく消す |
| ビルドの cache を作ってから `--only buildcache --apply`（例: 30 MB の層を `--output type=cacheonly` で作る） | `freed` に `docker system df` の前後の差と `(as Docker reports)` が出る。`df` の差（0）では出さない。タグを外すだけ（別のタグが残る）なら 0、`docker system df` が量を出さなければ `freed unknown` |
| `pgrep` が 2 で終わる（確かめられない） | Xcode・DeviceSupport・goimports・ビルドの cache・Chrome・Homebrew はどれも消さない。終了コード 1 |
| 偽の `brew` が古い版 `postgresql@17/17.5` を出し、偽の `lsof` がその中のファイルを開いている | Homebrew 分は消さず、開いている版を出す。終了コード 1。開いていなければ `HOMEBREW_NO_AUTOREMOVE=1` を付けた `brew cleanup --prune=all` が 1 回呼ばれる |
| 偽の `lsof` が一部だけ出して終了コード 1 で終わる | 古い版があれば Homebrew 分は消さない。終了コード 1 |
| 古い版があり、偽の `ps` に root の `/opt/homebrew/` のプログラムが出る | Homebrew 分は消さない。終了コード 1 |
| `bash /opt/homebrew/Library/Homebrew/brew.sh update` が動いている | Homebrew 分は消さない。終了コード 1 |
| 偽の `lsof` が古い版のフォルダそのもの（作業フォルダ）を出す／偽の `ps` が失敗する | どちらも Homebrew 分は消さない。名前が似た別の版（`17.55`）だけが開かれているなら消す |
| `http-tarballs` に、リンクが指す古いもの・指さない古いもの・新しいもの | 指さない古いものだけが消える |
| テスト用のシミュレーターが `Booted`／`simctl` の一覧が失敗する（偽の `xcrun`） | どちらも消さない。終了コード 1。消すときの命令には必ず `--set testing` が付き、`Clone <番号> of …` だけを指す |
| 差分インストール用の写しに 30 日超と最近のもの／`devicectl` が動いている | 古い方だけが消える／何も消さない。終了コード 1 |
| Puppeteer に、`revisions.js` に名前のある古い版・無い古い版・無い新しい版・zip | 名前の無い古い版と zip だけが消える |
| `revisions.js` から版が 1 つも読めない | Puppeteer 分は消さない。終了コード 1 |
| Playwright の `.links` に生きた場所か `/Volumes` の場所が 1 つある／`.links` が空／すべて消えている | 残す／残す／置き場ごと消す |
| VS Code が起動中／停止中 | 消さない。終了コード 1／`CacheStorage` だけが消え、隣の `IndexedDB` は残る |
| 更新ファイルの版が、入っている版より新しい（`1.10.0` と `1.9.0`、同じ版でビルド番号だけ新しい）・同じか古い | 新しいものは `kept:` で残り、同じか古いものだけが消える |
| 更新ファイルの識別子が入っているアプリと違う／そのアプリが無い | どちらも `kept:` で残る |
| 新しい 6 種の置き場が 1 つも無い Mac | 何も消さず、終了コード 0 |
