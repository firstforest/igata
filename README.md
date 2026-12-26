# Igata

型でありえない状態を防ぎ、保存するとすぐ画面に反映される、ブラウザ向けの2Dゲームエンジンの最初の版です。題材のゲーム「むれ」が `Game/` に入っています。

## 準備(Windows)

1. [Node.js](https://nodejs.org/) 22以上を入れます。
2. Leanを入れます。PowerShell(7.4.1以上)かコマンドプロンプトで、次を順に実行します。

   ```
   curl -O --location https://elan.lean-lang.org/elan-init.ps1
   powershell -ExecutionPolicy Bypass -f elan-init.ps1
   del elan-init.ps1
   ```

3. 新しいターミナルを開き、このフォルダで動かします。

   ```
   node igata.mjs dev
   ```

   最初の1回だけ、`lean-toolchain` に書いてあるLean 4.37.1が自動で入ります(約1GBのダウンロード)。
4. 表示された `http://localhost:5180` をブラウザで開きます。

ほかに要る道具はありません。`npm install` も不要です。elanを使わないなら、[Lean 4.37.1のzip](https://github.com/leanprover/lean4/releases/tag/v4.37.1)を展開し、その場所を環境変数 `IGATA_LEAN` に入れます。

確認はLinuxで行いました。Windowsの実機ではまだ動かしていません。

## 最初に試すこと

`node igata.mjs dev` を動かし、ゲームを始めた状態で、次のように直して保存します。

| 直す所 | 起こること |
|---|---|
| 画面右のつまみ | その場で変わる。「この値を保存」で `Game/tuning.json` に残る |
| `Game/Look.lean` の `"ちからつきた"` を別の言葉に | 遊んでいる状態のまま、見た目だけ変わる |
| `Game/Step.lean` の `d < 18` を `d < 60` に | 続きから、石を遠くで拾えるようになる |
| `Game/Step.lean` の `.leave d` を `.stay d` に | 倒れた敵を生きた群れに残そうとしたので、型エラーになる。画面は直前のコードで動き続ける |

「くり返す」を押すと、直近3秒の自分の操作を、直したコードで何度も再生します。「3秒前から」と時間のつまみで過去へ戻り、「ここから操作」でやり直せます。

## 読む順番

モデルが中心で、ほかはモデルに依存します。レビューは図と、上の3つから始められます。

| ファイル | 役目 |
|---|---|
| [`model.md`](model.md) | 状態と遷移、性質、何が何を持つかの図。自動生成。画面では `/model.html` |
| `Game/Traits.lean` | 種類をまたぐ規則。毒と凍結 |
| `Game/Enemy.lean`, `Game/Hero.lean` | 敵と主人公の状態と、起こりうる遷移 |
| `Game/World.lean` | 全体が何を持つか。場面の移り変わり |
| `Game/Tuning.lean` | つまみで動かす調整値と、その範囲 |
| `Game/Step.lean` | 状態と入力から、次の状態を作る |
| `Game/Look.lean`, `Game/Hear.lean` | 状態から絵を、合図から音を作る |
| `Igata/` | エンジンのLean側。群れ、索引、絵、音、`machine`、`trait`、`tuning` の書き方 |
| `host/` | ブラウザ側。描画、音、記録と巻き戻し、モデルの図 |
| `tools/` | 常駐コンパイラ、wasm作り、保存の見張り |
| `runtime/` | Leanの標準部品(wasm)と、つなぎのC |

## 状態と遷移の書き方

```lean
/-- 扉 -/
machine Door where
  /-- 閉 -/
  state Closed
  /-- 開 -/
  state Open where
    /-- 閉まるまで -/
    left : Pos
  /-- 置く -/
  entry place : Closed := {}
  /-- 開ける -/
  transition push (_d : Closed) : Open := { left := 60 }
  /-- 時がたつ -/
  transition tick (d : Open) : Open | Closed :=
    match d.left.pred? with
    | some left => .open { left }
    | none => .closed {}
```

- 説明(`/-- … -/`)が、そのまま図の名前になります。
- 状態ごとに別の型になります。開いている間だけ残り時間があり、閉じた扉を時間で閉じることはできません。
- 状態の値は、書いた `entry` と `transition` からしか作れません。書いた行き先へ行かない遷移もエラーです。
- 行き先を `| gone` にすると、消えることを表します。

`Crowd` は、1体ずつ存在が保証された群れです。`Ref` で指した相手は必ず名簿にいて、`sift` で減らした後は、古い参照を `follow` で付け替えないと使えません。

## 種類をまたぐ性質の書き方

位置や残り時間、毒のように、いろいろな物が同じ形で持つ事柄は、`trait` で1か所に書きます。

```lean
/-- 毒を受ける -/
trait Venomed where
  /-- 毒の残り -/
  venom : Option Pos
  /-- 毒を1ステップ進める -/
  action fester (s : Self) : Self := { venom := s.venom.bind (·.pred?) }

/-- 樽 -/
structure Barrel has Located, Venomed where
  /-- 中身 -/
  amount : Nat

/-- 位置と毒を持つ物なら、何にでも使える -/
def stagger [Located α] [Venomed α] (a : α) : α := Located.moveBy (Venomed.fester a) ⟨1, 0⟩
```

- `has` に並べると、欄が付き、`barrel.fester` と書けるようになります。`machine` の状態にも `state Alive has Located, Venomed where` と書けます。
- 性質の操作は、その性質の欄しか見えず、触れません。毒の操作から体力は変えられません。
- `has` に書いていない物へ使うと、型エラーになります。
- 欄を好きな値にする関数は作られません。`machine` の状態を外から変えられるのは、遷移と、持たせた性質の操作だけです。
- 操作の結果に `Self` を書けるのは、`Self`、`Option Self`、`Self × 型` の形です。操作は同じ状態に留まるので、別の状態へ移るのは必ず `transition` です。

どのゲームでも使う `Located` と `Timed` は `Igata/Traits.lean`、このゲームの毒と凍結は `Game/Traits.lean` にあります。

操作の中身は、使う側のコードへ展開されません。規則を `action` に書くと、直した時の反映も速くなります。

## 命令

| 命令 | すること |
|---|---|
| `node igata.mjs dev` | 手元で動かす |
| `node igata.mjs check` | 型を検査し、図を作り直す |
| `node igata.mjs run 記録.json --tick 600` | 画面なしで進め、状態を文字で出す |
| `node igata.mjs shot 記録.json --tick 600 --out 絵.png` | その時点の画像を作る(EdgeかChromeを使う) |
| `node igata.mjs same 記録.json` | 再生し直して、結果が完全に一致するか確かめる |
| `node igata.mjs bench --foes 10000` | 計算時間を測る |
| `node igata.mjs dist` | そのまま公開できる形を `dist/` に作る |

記録は、画面の「記録を保存」で `replays/` に入ります。省くと `--hold` で指定したボタンを押し続けるプレイになります。

## 測った速さ

4コアのLinuxで、ファイルの保存から画面に出るまでです。状態は保ったままです。

| 直した所 | 時間 |
|---|---|
| 調整値 | 約0.02秒 |
| 音 | 約0.1秒 |
| 見た目 | 0.2〜0.5秒 |
| 進め方 | 約0.5秒 |
| 主人公の規則 | 約0.3秒 |
| 敵の規則 | 0.5〜0.6秒 |
| 性質の規則(毒、凍結) | 0.6〜0.7秒 |
| 関数の名前や引数を変え、使う側も変わる | 約1.4秒 |
| 進め方と敵の規則など、上下のファイルを同時に直す | 約1.7秒 |
| 状態に欄を足す(最初から再生し直す) | 約1.9秒(短いプレイの再生を含む) |

規則の中身だけを直した時は、直していないファイルを検査し直しません。その代わり、変わった関数を使う式が新しい中身のもとでも型に合うことを、Leanの核の検査で確かめてから画面へ出します。合わなければ、いつもどおり検査し直して型エラーを出します。画面へ出した後にも、裏で全体を検査し直し、同じ結果になるかを突き合わせます。

計算は、敵が1万体で1ステップ約7ミリ秒、普段の規模で0.1ミリ秒未満です。GPUの描画時間は測っていません。

## まだできないこと

- **関数の引数や状態の欄を変えると、反映が1秒を超えます。** 使う側をすべて検査し直すためです。関数の中身だけなら1秒以内です。
- **長いプレイの途中で状態の型を変えたとき**は、最初から再生します。古い状態を新しい型へ移す変換は、まだありません。
- **記録に残るのは、操作と乱数の種です。** 途中でつまみを動かした履歴は残らず、再生には今の値を使います。
- **図は2種類です。** 処理の順番の図と、変更の前後を比べる表示はありません。
- **図に載らない遷移は、完全には防げません。** 同じファイルの中では状態をじかに作れるので、見つけたら `check` と図の画面で知らせます。

## Leanを新しくするとき

`runtime/rt.wasm` は、Lean 4.37.1に付いてくる `libleanrt.a` と `libInit.a` のwasm版を、Emscriptenのlibcとリンクした物です。Leanの版を変えたら作り直します。

1. Leanの配布物のwasm版から `libleanrt.a` と `libInit.a` を取り出します。
2. `embuilder build libc libdlmalloc libstubs libstandalonewasm-memgrow libc++-legacyexcept libc++abi-legacyexcept crt1_reactor` でlibcを用意します。
3. `wasm-ld --import-undefined --strip-debug --export-all --export-table --growable-table -z stack-size=1048576 --initial-heap=33554432 --max-memory=2147483648 --entry=_initialize --whole-archive libleanrt.a libInit.a --no-whole-archive <libc一式>` でリンクします。
4. `runtime/include/lean` を新しい版の物に替えます。
5. `tools/Serve.lean` を確かめます。Leanの非公開の部分(`impureExt`、`closedTermCacheExt`、`simpleGroundDeclExt`、`specCacheExt`、`Kernel.Environment.add`)に触れているので、ここが壊れやすい所です。

`host/dagre.min.js` は図の配置に使う [dagre](https://github.com/dagrejs/dagre)(MIT)です。
