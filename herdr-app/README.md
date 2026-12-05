# Herdr app の設定

Herdr のデスクトップアプリ（`herdr-app`）の設定。`~/.config/herdr-app` はこのフォルダへの
symlink で、Herdr は動きながらここを読む（保存すれば即座に反映される）。

**方針: 本家に乗る。** Mod は部分的な改善にとどめ、標準の部品を写す（clone する）のは
目的に要る最小限だけにする。写した部品には本家の改善が届かないため、写すたびに
版上げのときの手間が 1 つ増える。小さな不便は、キー・設定・既存のコマンドで済ませる。

## 目次

- [置いているもの](#置いているもの)
- [キーの割り当て](#キーの割り当て)
- [Herdr の中のブラウザ](#herdr-の中のブラウザ)
- [保守](#保守)
- [困ったとき](#困ったとき)

## 置いているもの

`.gitignore` は「全部を除外し、持ち主が決めたものだけを戻す」形。Herdr が書くもの
（`view.json`・`shared.json`・`data/` など）と、Herdr が起動のたびに書き直すもの
（標準の Mod とレイアウト、`AGENTS.md`、型定義）は追跡しない。

| 追跡するもの | 中身 |
| --- | --- |
| `settings.json` | 見た目と動きの設定。`minimum_contrast: 1.6`（読みにくい色の文字だけ白か黒に寄せる） |
| `keys.json` | キーの割り当て（[下の表](#キーの割り当て)） |
| `themes/*.json` | 持ち主が足した色の組み合わせ（`atom-one-dark`・`win98`） |
| `programs.json` | 「+」メニューの Browser。`herdr-web-browser install-desktop` が作る |
| `layouts/my-main.json` | 標準の `main` の写し。いま表示しているレイアウト |
| `mods/my-files/` | 標準の `files` の写し。行をターミナルへドラッグすると絶対パスが入る |
| `mods/file-explorer/` | 他の人の Mod（下の表）。無改変で取り込み、`LICENSE` と `NOTICE` を添える |
| `mods/browser-link/` | 自作。`⌘` クリックした `http(s)://` のリンクを Herdr の中のブラウザで開く |

### my-main で標準の main から変えたところ

| 場所 | 変更 | 理由 |
| --- | --- | --- |
| 右のパネル（`panel-body`） | Files の中身を `my-files` に差し替え、Files と Changes の間に `file-explorer` を追加（並びは `files` → `file-explorer` → `changes`） | ドラッグで絶対パスを入れるため。標準の `files` にはドラッグが無い |
| ペインの枠（`pane`） | 標準の `lone: true` をやめ、既定（分割したときだけ枠と見出しを出す）に戻した | ペインが 1 つのタブで、見出しがタブと二重に見えないように |
| 根（root） | `link_handlers: ["browser-link"]` | リンクのクリックを Herdr の中のブラウザへ渡すため |

### 取り込んだ他の人の Mod

| Mod | 取り込んだ版 | 使用許諾 | 動かすもの |
| --- | --- | --- | --- |
| [wiraperdana/herdr-file-explorer](https://github.com/wiraperdana/herdr-file-explorer) | `0907b4f` | Apache-2.0 | `sh`・`git`・`cp`・`mv`・`rm`・`trash`・`hc` など。ファイルを変えるのは、右クリックの操作・`⌥` を押しながらのドラッグ（移動）・Finder からのドロップだけ。ドロップは、ツリーの外からならコピー、File Explorer のルートフォルダ配下にある項目なら（折りたたまれていても）移動、別の機械のスペースならその機械へ送る。インターネットには繋がない |

## キーの割り当て

**⌘ + 1 キーで完結させる。** 3 キー以上は `⌃⇧Tab`（`⌃Tab` と対の標準）だけ。

| 分類 | キー | 操作 |
| --- | --- | --- |
| アプリ | `⌘Q` / `⌘H` / `⌘M` | 終了 / 隠す / しまう |
| | `⌘,` / `⌘/` | 設定 / ヘルプ |
| | `⌘=` `⌘+` / `⌘-` / `⌘0` | 拡大 / 縮小 / 元の大きさ |
| タブ | `⌘T` | 新しいタブ |
| | `⌘1`〜`⌘9` | N 番目のタブ |
| | `⌃Tab` / `⌃⇧Tab` | 次 / 前のタブ |
| | `F2` | タブの名前を変える |
| ペイン | `⌘D` / `⌘S` | 右 / 下に分割 |
| | `⌘I` `⌘J` `⌘K` `⌘L` | 上・左・下・右のペインへ移る（矢印キーと同じ並び） |
| | `⌘W` | ペインを閉じる（最後の 1 つならタブごと閉じる） |
| | `⌘↩` | ペインを拡大する・戻す |
| エージェント | `⌘]` / `⌘[` | 次 / 前のエージェント |
| スペース | `⌘N` | 新しいスペース |
| | `⌃1`〜`⌃9` | N 番目のスペース |
| | `⇧F2` | スペースの名前を変える |
| 探す | `⌘P` | コマンドパレット（ほとんどの操作を名前で探せる） |
| | `⌘G` | タブを探す（picker） |
| パネル | `⌘B` | 左の欄の開閉 |
| | `⌘R` | 右のパネルの開閉（my-main のみ） |
| | `⌘E` | 右のパネルを File Explorer に切り替える（my-main のみ。閉じていたら続けて `⌘R`） |
| ブラウザ | `⌘O` | ブラウザのメニュー |

ターミナルにいるときだけ効くキー（`terminal` 節）:

| キー | 操作 |
| --- | --- |
| `⌘F` | ターミナル内を検索 |
| `⌘A` / `⌘C` / `⌘V` | すべて選択 / コピー / 貼り付け |
| `⌃V` | 画像を貼り付け |
| `⌥←` / `⌥→` / `⌥⌫` | 単語単位で移る / 消す |
| `⌘←` / `⌘→` / `⌘⌫` | 行頭・行末へ移る / 行頭まで消す |

### キーを決めるときの決まり

| 決まり | 理由 |
| --- | --- |
| `⌘` + 1 文字を使う | ターミナルのプログラムには `⌘` が届かないので、取り合いにならない |
| `⌃` + 1 文字は使わない | Claude Code やシェルが自分で使う（`⌃C`・`⌃R`・`⌃A` など） |
| `⌘` + 矢印はペインの移動に使わない | `terminal` 節で行頭・行末への移動に使っている |
| `⌘X`・`⌘Z` は使わない | 入力欄の切り取り・取り消しとぶつかる |
| 使う頻度が低いものは割り当てない | コマンドパレット（`⌘P`）から名前で呼べる |

`⌘↩` は、ダイアログの入力欄にいる間だけ「入力の確定」になる。拡大したい場面とは重ならない。

割り当てていない操作:

| 操作 | 代わりの使い方 |
| --- | --- |
| ペインの入れ替え | パレット、またはペイン上部のつまみをドラッグ |
| スペースの次・前、レイアウトの切り替え | パレット |
| 境目を動かす | 境目をドラッグ（パレットには出ない） |
| N 番目のエージェントへ飛ぶ | `herdr-app do agent.select --index N`（パレットには出ない） |
| ほかのアプリを隠す | メニューバーの「Herdr」（パレットには出ない） |

## Herdr の中のブラウザ

[MattJColes/herdr-web-browser](https://github.com/MattJColes/herdr-web-browser) を使う。
ページは横のペインで開き、エージェントも同じページを見て操作できる。

| 置き場 | 中身 | 追跡 |
| --- | --- | --- |
| `~/.local/share/herdr-web-browser` | ソースと組み立てた本体（`v1.6.2` のタグ） | しない |
| `~/.local/bin/herdr-web-browser` | 本体への symlink（`install-cli`） | しない |
| `mods/herdr-web-browser*`（5 つ） | `install-desktop` が置く Mod | しない（版を上げたら置き直す） |
| `~/.local/state/herdr/plugins/herdr-web-browser/` | 専用の Chrome のプロフィールと取り込んだログイン | しない |
| `mods/browser-link/` | リンクを渡す自作の Mod | **する** |
| `patches/herdr-web-browser-cmd-keys.patch` | 本体に当てる手元の直し（[下](#-キー)） | **する** |
| `~/.claude/skills/herdr-web-browser/` | Claude Code の skill（`install-agents`）。Codex には `agent-bridge` の symlink で渡す | **する**（dotfiles 側） |

Rust は mise で入れる（`~/.config/mise/config.toml` の `rust = "stable"`）。

### リンクのクリック

本家はターミナル版 Herdr のプラグインにしかリンクの受け口を持たない。デスクトップ版では
`browser-link` が受ける。

| 決まり | 中身 |
| --- | --- |
| 受けるリンク | `http://` と `https://` のすべて |
| 開く場所 | クリックしたペインの横（ターミナルの番号を `HC_TERMINAL_ID` で渡す） |
| 待ち方 | 裏で起動し、2 秒だけ様子を見る。読み込みは待たない（本体は最大 30 秒待つため） |
| 失敗したとき | 2 秒以内に失敗で終わったら、普段のブラウザで開く |
| 別の機械のターミナル | 普段のブラウザで開く |

### ⌘ キー

本体は `⌃` のキーしか扱わないので、手元の直し（`patches/herdr-web-browser-cmd-keys.patch`）を当てて組み立てる。
起動時に、`⌘` も含めてキーを受け取る方式（kitty のキーボード方式）と、貼り付けをまとめて受け取る方式を宣言する。

| キー | 動き | 仕組み |
| --- | --- | --- |
| `⌘C` / `⌘X` | ページか入力欄で選んだ文字をコピー / 切り取り。パスワード欄からはコピーしない | Herdr のコピーは、ターミナルで何も選んでいなければキーをブラウザへ渡す。ブラウザが OSC 52 でクリップボードへ書く。切り取りは、クリップボードを読み返して入ったと確かめてから消す（編集できない文字は消えない） |
| `⌘V` | ページの入力欄かアドレス欄へ貼り付け | Herdr の貼り付けが送る文字を受けて入れる |
| `⌘Z` / `⌘⇧Z` | 取り消し / やり直し | ページの `execCommand` |

**効かない `⌘` キー:** Herdr が先に使うキーは、ブラウザに届かない。ブラウザ自身の `⌃` のキーで代わりにする。

| キー | Herdr での意味 | ブラウザでの代わり |
| --- | --- | --- |
| `⌘A` | ターミナルの全選択 | 入力欄の中で 3 回クリック |
| `⌘F` | ターミナル内の検索 | `⌃L` でアドレス欄を開き `/文字` |
| `⌘L` / `⌘R` / `⌘[` `⌘]` | ペインの移動 / パネル / エージェントの移動 | `⌃L` アドレス欄 / `⌃R` 再読み込み / `⌃B` `⌃F` 戻る・進む |
| `⌘T` / `⌘W` | タブ / ペイン | `⌃N` `⌃P` でブラウザのタブを移る、`⌃Q` で表示を閉じる |

本物の Chrome のウィンドウで使いたいときは、`⌃E`（表示の切り替え）で普通のウィンドウに切り替える。

### 取り込んだログイン

開発・AI と資料・会社・Google の 23 サイト。取り込んだサイトには、このブラウザを使う
**すべてのエージェントがあなたとして入れる**。

**取り込まないもの:** 銀行・証券・freee・マネーフォワード・1Password・Amazon・Apple。
エージェントが送金・売買・購入までできてしまう。

足すときはブラウザの歯車から選ぶ（または `herdr-web-browser import-logins <サイト>`）。
最初の 1 回は macOS がキーチェーンの許可を求めるので、持ち主が押す。

## 保守

### Herdr の版が上がったとき

| 確認すること | どうやって |
| --- | --- |
| 写した部品に入れたい改善が本家に入ったか | 変更履歴（[CHANGELOG.md](https://github.com/herdrdev/herdr-app/blob/master/CHANGELOG.md)）の `files` と Herdr レイアウトの項目を読む |
| 写し直す | 下の手順 |
| キーの既定が増えたか | `keys.json` は手で編集済みなので、新しい既定のキーは**自動では入らない**。変更履歴の「keys.json に足して」を拾う |

写し直す手順（`my-files`）: Herdr が起動していることを確かめ、古い写しをよけてから写し直す。写しに失敗したら、よけた写しを元に戻す。

```sh
cd ~/.config/herdr-app && herdr-app status >/dev/null && old=$(mktemp -d) && mv mods/my-files "$old/" && { herdr-app do mod.clone '{"name":"files","as":"my-files"}' || { mv "$old/my-files" mods/ && false; }; }
```

続けて、`mods/my-files/main.js` の行を作る箇所（`.id(` で `file-` から始まる要素）で、
`.on_click` の直前に次の 1 行を当て直し、`herdr-app check mods/my-files` で確かめる。

```js
.drag_paths([`${this.root}/${path}`], { on: this.on ?? null })
```

写し直す手順（`my-main`）: `herdr-app do layout.clone '{"name":"main","as":"my-main-new"}'` で写し、
[標準の main から変えたところ](#my-main-で標準の-main-から変えたところ)の 3 か所を当て直してから、
`my-main.json` と入れ替える。`layout.clone` は写しの方へ表示を切り替えるので、最後に
`herdr-app do layout.switch '{"name":"my-main"}'` で戻す（戻さないと my-main 専用の `⌘E`・`⌘R` が効かない）。

### 他の人の Mod を足す・上げる

1. 使用許諾と、動かすコマンド・ネットへの接続を読む
2. **別の場所にまとめて取ってから、フォルダごと `mods/` へ移す。** 1 ファイルずつ書くと、
   `mod.json` より先に `main.js` を見つけた Herdr が、既定の置き場所（右側）に自動で並べてしまう
3. `herdr-app check mods/<名前>`
4. `.gitignore` に `!mods/<名前>/` と `!mods/<名前>/**` を足す（`gpui-kit.d.ts` は除く）
5. 上の「取り込んだ他の人の Mod」の表に、版と使用許諾を書く

### ブラウザを上げる

最新のリリースへ上げ、手元の直しを当てて組み立て直してから、Herdr 用の Mod 5 つ・skill・専用の Chrome を置き直す。
前の版に当てた直しだけを外してから版を移る。それ以外の変更が残っていたら、そこで止まる。
この置き場では変更を登録（コミット）しない。直しは dotfiles の `patches/` だけに置く。
`install-browser` は動いているブラウザを終了して開き直すので、ブラウザで書きかけのものがあれば先に済ませる。

```sh
cd ~/.local/share/herdr-web-browser &&
  tag=$(gh api repos/MattJColes/herdr-web-browser/releases/latest --jq .tag_name) &&
  patch=~/dev/me/dotfiles/herdr-app/patches/herdr-web-browser-cmd-keys.patch &&
  { test -z "$(git status --porcelain)" || { git apply --reverse --check "$patch" && git apply --reverse "$patch"; }; } &&
  test -z "$(git status --porcelain)" && git fetch --tags && git checkout --no-overwrite-ignore "$tag" &&
  git apply "$patch" &&
  mise exec -- cargo build --release --locked &&
  herdr-web-browser install-desktop &&
  herdr-web-browser install-agents &&
  herdr-web-browser install-browser
```

`install-agents` は `~/.codex/AGENTS.md` にも節を足す。Codex には `agent-bridge` の symlink で
skill を渡しているので、**足された節は消す**（手順の正本を skill 1 か所にするため）。
`install-desktop` は、ブラウザのメニューに既にキーがあれば `⌘⇧B` を足さない。
組み立て直しても、開いているブラウザの表示は古い本体のまま動き続ける。上げた後は、ブラウザのペインを
閉じて開き直す（`ps -o lstart,command -ax | grep '[h]erdr-web-browser.*view'` の起動時刻で確かめられる）。
`git apply` が失敗したら、本体の `src/view.rs` が変わって直しが当たらなくなっている。新しい版に合わせて
直しを作り直し、`patches/` の差分を置き換える（本体が `⌘` を扱うようになっていれば、直しごと消す）。

### 新しい Mac

dotfiles を置けば、設定・キー・my-main・自作と取り込んだ Mod は揃う。ブラウザ本体は
macsetup に入っていないので、次の手順で入れる。最初は `herdr-web-browser` の命令がまだ無いので、
組み立てた本体を直接呼んで `install-cli` から始める。終わったらログインの取り込みもやり直す。`install-agents` が `~/.codex/AGENTS.md` に足す節は、上と同じく消す。

```sh
tag=$(gh api repos/MattJColes/herdr-web-browser/releases/latest --jq .tag_name) &&
  git clone --branch "$tag" https://github.com/MattJColes/herdr-web-browser ~/.local/share/herdr-web-browser &&
  cd ~/.local/share/herdr-web-browser &&
  git apply ~/dev/me/dotfiles/herdr-app/patches/herdr-web-browser-cmd-keys.patch &&
  mise exec -- cargo build --release --locked &&
  ./target/release/herdr-web-browser install-cli &&
  ./target/release/herdr-web-browser install-browser &&
  ./target/release/herdr-web-browser install-desktop &&
  ./target/release/herdr-web-browser install-agents
```

リンクを受ける Mod が `herdr-web-browser` を見つけられないと、リンクは普段のブラウザで開く。
Finder や Dock から起動した Herdr は `~/.local/bin` を自分で PATH に補うので、`install-cli` の
リンクがあれば足りる。開かないときは `ls -l ~/.local/bin/herdr-web-browser` でリンクを確かめる。

どのレイアウトを表示するかは dotfiles に入らない（Herdr が `shared.json` に持つ）。新しい Mac の Herdr は
標準の `main` で開くので、起動したら my-main に切り替える。切り替えないと、my-main 専用のキー・
ドラッグできる Files・リンクの受け口が効かない。

```sh
herdr-app do layout.switch '{"name":"my-main"}'
```

## 困ったとき

| 症状 | 原因と対処 |
| --- | --- |
| `herdr-app do` が `no Herdr window` で失敗する | アプリが起動していない。`open -a Herdr` |
| Mod を足したら、同じパネルが画面の端にもう 1 つ出た | 1 ファイルずつ書いたため（[上の 2](#他の人の-mod-を足す上げる)）。`layouts/my-main.json` の根の `children` から、その Mod の block を消す |
| 標準の Mod やレイアウトを直接直したら、元に戻った | 起動のたびに本家の版へ戻され、直したものは `<名前>-edited` に退避される。写してから直す |
| ブラウザを組み立て直したのに、動きが変わらない | 開いていた表示が古い本体のまま動いている。ブラウザのペインを閉じて開き直す |
| キーを押しても何も起きない | `herdr-app status` の `errors` を見る。my-main 専用のキーは、ほかのレイアウトでは効かない |
| ドラッグしたパスの前に空白が入らない | 本体の決まり（必要なときだけ `'...'` で囲み、後ろに空白 1 つ）。Mod や設定からは変えられない |
| 別のスペースから戻ると File Explorer のパネルが閉じている | スペースごとに戻す対象は共有の設定 `workspace.panels`（`files` と `changes`）で決まり、`file-explorer` が入っていないため。この一覧に `file-explorer` が入れば戻るが、値は Herdr が管理する `shared.json` の中にあり、外から変える命令が無い。そのため`⌘E` → `⌘R` で開き直す（`⌘R` だけだと、前に開いていた Files か Changes が開くことがある） |
