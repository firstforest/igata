# Igata

Lean 4で書く、2Dブラウザゲームエンジンです。試作のゲームは、群れと戦う「むれ」(`games/mure/`)、ターン制のパズル「かたむき」(`games/katamuki/`)、横スクロールアクション「ぴょん」(`games/pyon/`)、兵を作って攻める「とりで」(`games/toride/`)、何でも掴んで投げる「ぶんなげ」(`games/bunnage/`)です。

- **ありえない状態を型で防ぎます。** 死亡中の敵に毒を与えるコードも、消えた敵を狙う弾も、コンパイルが通りません。
- **図でレビューできます。** 状態と遷移、何が何を持つかの図を、コードから[自動で作ります](games/mure/model.md)。
- **保存すると、遊んでいる状態のまま画面が変わります。**
- **同じ操作なら、必ず同じ結果になります。** 巻き戻し、リプレイ、画面なしの実行ができます。

## 始め方(Windows)

PowerShellで、上から順に実行します。

### 最初の1回だけ

1. Gitと[mise](https://mise.jdx.dev/)を入れます。miseは、igataが使うLeanとDenoを入れる道具です。

   ```powershell
   winget install Git.Git
   winget install jdx.mise
   ```

2. PowerShellを開き直し、miseの版を見ます。

   ```powershell
   mise --version
   ```

   Leanを入れられるのは `2026.11.15` からです。それより古ければ、`mise self-update` で新しくします。

3. igataをダウンロードし、できた `igata` フォルダに入ります。

   ```powershell
   git clone https://github.com/firstforest/igata
   cd igata
   ```

4. igataの設定をmiseに許可し、LeanとDenoを入れます。合わせて約700MBをダウンロードします。

   ```powershell
   mise trust
   mise install
   ```

### 遊ぶ時

1. `igata` フォルダで、ゲームを選んで起動します。

   ```powershell
   mise igata dev --game mure
   ```

   | ゲーム | `--game` に書く名前 |
   |---|---|
   | むれ | `mure` |
   | かたむき | `katamuki` |
   | ぴょん | `pyon` |
   | とりで | `toride` |
   | ぶんなげ | `bunnage` |

2. ブラウザで <http://localhost:5180> を開きます。

3. 終わる時は、起動したPowerShellで `Ctrl+C` を押します。

miseを使わずに入れたLeanで動かすなら、そのフォルダを環境変数 `IGATA_LEAN` に入れます。

## 試す

「むれ」を起動したまま、`games/mure/` の次の所を直して保存します。

| 直す所 | 起こること |
|---|---|
| 画面右のつまみ | その場で変わる |
| `Game/Look.lean` の `"ちからつきた"` | 見た目だけ変わる |
| `Game/Settle.lean` の `d < 18` を `d < 60` に | 石を遠くで拾える |
| `Game/Settle.lean` の `.leave f` を `.stay f` に | 倒れた敵を群れに残せず、型エラーになる |

「くり返す」は、直近3秒の操作を新しいコードで再生し続けます。

## 構成

```
入力、乱数の種
      ↓
games/名前/Game/(純粋なLean)   モデル ← 進行、見た目、音
      ↓ 図形と音の一覧
host/(ブラウザ)                 描画、音、記録と巻き戻し
```

**エンジン**

| 場所 | 役目 |
|---|---|
| `Igata/` | ゲームが使うLeanの部品 |
| `host/` | ブラウザ側 |
| `tools/`、`runtime/`、`igata.mjs` | コンパイル、wasm、命令 |

**ゲーム「むれ」**(`games/mure/`)。上から順に読みます。

| 場所 | 役目 |
|---|---|
| [`model.md`](games/mure/model.md) | モデルの図。画面では `/model.html` |
| `Game/Traits.lean` | 種類をまたぐ規則 |
| `Game/Enemy.lean`、`Game/Hero.lean` | 敵と主人公の状態と遷移 |
| `Game/Phase.lean` | 場面と戦いが何を持つか。起きたことの一覧 |
| `Game/Effects.lean` | 演出の状態。起きたことから作る |
| `Game/World.lean` | 場面と演出を合わせた全体 |
| `Game/Tuning.lean` | つまみで動かす値 |
| `Game/Palette.lean` | 色の役割と配色 |
| `Game/Actions.lean` | 遊びの操作と、割り当てるキーと指の動き |
| `Game/Stage.lean` | 1ステップの中で受け渡す物 |
| `Game/Move.lean`、`Game/Strike.lean`、`Game/Settle.lean` | 動く、当てる、受けて入れ替わる |
| `Game/Step.lean` | 段をつなぐ |
| `Game/Screen.lean` | 題名と強化の画面。描画と押した判定の元 |
| `Game/Look.lean`、`Game/Hear.lean`、`Game/Music.lean` | 見た目、音、曲 |
| `Test/Rules.lean` | 筋書きと、いつでも成り立つこと |

**ゲーム「かたむき」**(`games/katamuki/`)。上から順に読みます。

| 場所 | 役目 |
|---|---|
| [`model.md`](games/katamuki/model.md) | モデルの図 |
| `Game/Board.lean` | 升、駒、盤 |
| `Game/Level.lean` | 面。読めない地図は型エラーになる |
| `Game/Phase.lean` | 場面と解いている途中。起きたことの一覧 |
| `Game/Palette.lean` | 色の役割と配色 |
| `Game/Effects.lean`、`Game/World.lean`、`Game/Tuning.lean` | 演出、全体、つまみ |
| `Game/Actions.lean` | 遊びの操作と、割り当てるキーと指の動き |
| `Game/Roll.lean` | 一手の段と、そのつなぎ |
| `Game/Step.lean` | 操作を一手にし、場面を進める |
| `Game/Paint.lean`、`Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | 盤の絵、画面、見た目、音 |
| `Test/Rules.lean` | 筋書き、決まり、面が最短の手数で解けること |

**ゲーム「ぴょん」**(`games/pyon/`)。上から順に読みます。

| 場所 | 役目 |
|---|---|
| [`model.md`](games/pyon/model.md) | モデルの図 |
| `Game/Field.lean` | 地形と動く葉。ぶつかる所と立てる所を求める |
| `Game/Course.lean` | 道のり。読めない地図と、宙に浮いた虫は型エラーになる |
| `Game/Traits.lean`、`Game/Frog.lean`、`Game/Bug.lean` | 走る性質、カエルと虫の状態と遷移 |
| `Game/Phase.lean` | 場面と道の途中。起きたことの一覧 |
| `Game/Effects.lean`、`Game/World.lean`、`Game/Tuning.lean` | 演出とカメラ、全体、つまみ |
| `Game/Palette.lean` | 色の役割と配色 |
| `Game/Actions.lean` | 遊びの操作と、割り当てるキーと指の動き |
| `Game/Move.lean`、`Game/Meet.lean` | 動く、触れる。1ステップの段と、そのつなぎ |
| `Game/Step.lean` | 場面を進める |
| `Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | 画面、見た目、音 |
| `Test/Rules.lean` | 筋書き、決まり、どの道も池まで行けること |

**ゲーム「とりで」**(`games/toride/`)。上から順に読みます。

| 場所 | 役目 |
|---|---|
| [`model.md`](games/toride/model.md) | モデルの図 |
| `Game/Side.lean`、`Game/Land.lean`、`Game/Way.lean` | 陣営、地形、道探し |
| `Game/Troop.lean` | 働き手と兵の状態と遷移 |
| `Game/Phase.lean` | 軍、戦い、場面が何を持つか。起きたことの一覧 |
| `Game/Effects.lean`、`Game/World.lean`、`Game/Tuning.lean` | 演出、全体、つまみ |
| `Game/Palette.lean` | 色の役割と配色 |
| `Game/Actions.lean`、`Game/Hand.lean` | 操作、選択と命令 |
| `Game/Rival.lean` | 相手の考え |
| `Game/Stage.lean`、`Game/Decide.lean`、`Game/Move.lean`、`Game/Strike.lean`、`Game/Settle.lean`、`Game/Step.lean` | 1ステップの段と、そのつなぎ |
| `Game/Paint.lean`、`Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | 戦場の絵、画面、見た目、音 |
| `Test/Rules.lean` | 筋書きと決まり |

**ゲーム「ぶんなげ」**(`games/bunnage/`)。上から順に読みます。

| 場所 | 役目 |
|---|---|
| [`model.md`](games/bunnage/model.md) | モデルの図 |
| `Game/Kind.lean`、`Game/Land.lean` | レベル、敵と物の数値、地図 |
| `Game/Traits.lean`、`Game/Body.lean` | 敵と物の性質、状態と遷移 |
| `Game/Phase.lean` | 主人公、戦い、場面が何を持つか。起きたことの一覧 |
| `Game/Effects.lean`、`Game/World.lean`、`Game/Tuning.lean` | 演出、全体、つまみ |
| `Game/Palette.lean` | 色の役割と配色 |
| `Game/Actions.lean`、`Game/Hand.lean` | 操作、掴むと投げる |
| `Game/Stage.lean`、`Game/Move.lean`、`Game/Strike.lean`、`Game/Settle.lean`、`Game/Step.lean` | 1ステップの段と、そのつなぎ |
| `Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | 画面、見た目、音 |
| `Test/Rules.lean` | 筋書き、決まり、レベルが足りた時だけ先へ行けること |

エディタでは、エンジンはこのフォルダを、ゲームは `games/名前/` を開きます。`lakefile.toml` はエディタだけが使います。

### ゲームを足す

`games/名前/Game/` に `.lean` を置き、命令に `--game 名前` を付けます。エンジンとの約束は次だけです。

| 名前 | 型 |
|---|---|
| `Game.Tuning` | `tuning` で書く |
| `Game.Action` | `actions` で書く |
| `Game.World`、`Game.Cue` | 自由 |
| `Game.init` | `UInt32 → World` |
| `Game.step` | `[Tuning] → World → Input → World × Array Cue` |
| `Game.look` | `[Tuning] → World → FloatArray` |
| `Game.heard` | `Array Cue → FloatArray` |
| `Game.dump` | `World → String` |

ページを閉じても残す物は、`saves World.欄` で選びます。鳴らし続ける曲は、`plays 関数` で選びます。

関数には、`games/mure/` と同じ `@[export …]` を付けます。`[Tuning]` は、つまみを使わなくても書きます。

詳しくは、[モデルの書き方](docs/model.md)、[1ステップの書き方](docs/step.md)、[操作の書き方](docs/actions.md)、[ゲーム内の画面の書き方](docs/ui.md)、[色の書き方](docs/palette.md)、[動きの書き方](docs/motion.md)、[カメラの書き方](docs/camera.md)、[残す物の書き方](docs/save.md)、[曲の書き方](docs/music.md)、[地図の書き方](docs/chart.md)、[動きの確かめ方](docs/test.md)、[反映の仕組み](docs/reload.md)、[Leanの版の上げ方](docs/lean-upgrade.md)を見てください。

## 命令

`--game 名前` でゲームを選びます。`check`、`diff`、`test` は、省くとすべてのゲームを確かめます。ゲームの中の記録を渡す時も省けます。

| 命令 | すること |
|---|---|
| `mise igata dev` | 手元で動かす |
| `mise igata check` | 型と境目を検査し、図を作り直す |
| `mise igata diff` | 図の、`main` から分かれた後の変更を、PRに貼れるMarkdownで出す。`--since` で相手を変える |
| `mise igata test` | 筋書きと、いつでも成り立つことを、画面なしで確かめる |
| `mise igata run 記録.json --tick 600` | 画面なしで進め、状態を文字で出す |
| `mise igata shot 記録.json --tick 600 --out 絵.png` | その時点の画像を作る |
| `mise igata page "tap enter; hold right 60; film 3 10"` | 実際の画面を裏で操作し、撮る |
| `mise igata same 記録.json` | 再生が完全に一致するか確かめる |
| `mise igata bench --game mure --set maxFoes=10000,spawnCount=200,spawnEvery=1` | 計算時間を測る |
| `mise igata reload` | 反映が、変えた所だけの検査で済むか確かめる |
| `mise igata dist` | 公開できる形を `dist/` に作る |

記録は、画面の「記録を保存」で、ゲームの `replays/` に入ります。省くと、`--hold` の操作を押し続けます。

`page` は、画面なしのEdgeかChromeで開発用の画面を開きます。つまみ、エラー表示、モデルの図(`open /model.html`、変更前との差分は `open /model.html?since=main`)も撮れます。書ける操作は `mise igata` で出ます。

- 絵は `.igata/page/` に入り、次に動かすと消えます。残すなら `--out` で場所を変えます。
- ブラウザのエラーと、コンソールへの出力も出します。エラーがあれば失敗で終わります。
- 時計を止めて1ステップずつ進めるので、同じ操作なら同じ絵になり、画面の計算時間は0のままです。

## まだできないこと

- 長いプレイの途中で状態の型を変えると、最初から再生します。新しい型へ移す変換はありません。
- 記録に、途中で動かしたつまみの履歴は残りません。

図の配置に[dagre](https://github.com/dagrejs/dagre)(MIT)を使っています。
