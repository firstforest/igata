# Igata

Lean 4で書く、2Dブラウザゲームエンジンです。試作のゲーム「むれ」が `games/mure/` に入っています。

- **ありえない状態を型で防ぎます。** 死亡中の敵に毒を与えるコードも、消えた敵を狙う弾も、コンパイルが通りません。これを、速さやほかの都合より優先します。
- **図でレビューできます。** 状態と遷移、何が何を持つかの図を、コードから[自動で作ります](games/mure/model.md)。
- **保存すると、遊んでいる状態のまま画面が変わります。**
- **同じ操作なら、必ず同じ結果になります。** 巻き戻し、リプレイ、画面なしの実行ができます。

GUIエディタ、他人向けの汎用機能、通信対戦は作りません。

## 始め方(Windows)

1. [Node.js](https://nodejs.org/) 22以上を入れます。
2. コマンドプロンプトでLeanを入れます。

   ```
   curl -O --location https://elan.lean-lang.org/elan-init.ps1
   powershell -ExecutionPolicy Bypass -f elan-init.ps1
   del elan-init.ps1
   ```

3. 新しいターミナルを開き、このフォルダで動かします。初回は、Lean本体(約1GB)が自動で入ります。

   ```
   node igata.mjs dev
   ```

4. `http://localhost:5180` を開きます。

elanを使わないなら、[Leanのzip](https://github.com/leanprover/lean4/releases/tag/v4.37.1)を展開した場所を、環境変数 `IGATA_LEAN` に入れます。Windowsの実機では、まだ確認していません。

## 試す

ゲームを始めて、`games/mure/` の次の所を直して保存します。

| 直す所 | 起こること |
|---|---|
| 画面右のつまみ | その場で変わる |
| `Game/Look.lean` の `"ちからつきた"` | 見た目だけ変わる |
| `Game/Settle.lean` の `d < 18` を `d < 60` に | 石を遠くで拾える |
| `Game/Settle.lean` の `.leave d` を `.stay d` に | 倒れた敵を群れに残せず、型エラーになる |

「くり返す」は、直近3秒の操作を新しいコードで再生し続けます。

## 構成

```
入力、乱数の種
      ↓
games/名前/Game/(純粋なLean)   モデル ← 進行、見た目、音
      ↓ 図形と音の一覧
host/(ブラウザ)                 描画、音、記録と巻き戻し
```

ゲームはエンジンを使い、エンジンはゲームを知りません。逆向きの依存は `check` が見つけます。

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
| `Game/World.lean` | 全体が何を持つか |
| `Game/Tuning.lean` | つまみで動かす値 |
| `Game/Stage.lean` | 1ステップの中で受け渡す物 |
| `Game/Move.lean`、`Game/Strike.lean`、`Game/Settle.lean` | 動く、当てる、受けて入れ替わる |
| `Game/Step.lean` | 段をつなぐ |
| `Game/Screen.lean` | 題名と強化の画面。描画と押した判定の元 |
| `Game/Look.lean`、`Game/Hear.lean` | 見た目と音 |
| `Test/Rules.lean` | 筋書きと、いつでも成り立つこと |

エディタでは、エンジンはこのフォルダを、ゲームは `games/mure/` を開きます。

### ゲームを足す

`games/名前/Game/` に `.lean` を置き、命令に `--game 名前` を付けます。エンジンとの約束は次だけです。

| 名前 | 型 |
|---|---|
| `Game.Tuning` | `tuning` で書く |
| `Game.World`、`Game.Cue` | 自由 |
| `Game.init` | `UInt32 → World` |
| `Game.step` | `[Tuning] → World → Input → World × Array Cue` |
| `Game.look` | `[Tuning] → World → FloatArray` |
| `Game.heard` | `Array Cue → FloatArray` |
| `Game.dump` | `World → String` |

関数には、`games/mure/` と同じ `@[export …]` を付けます。`[Tuning]` は、つまみを使わなくても書きます。

詳しくは、[モデルの書き方](docs/model.md)、[1ステップの書き方](docs/step.md)、[ゲーム内の画面の書き方](docs/ui.md)、[動きの確かめ方](docs/test.md)、[反映の仕組みと時間](docs/reload.md)、[Leanの版の上げ方](docs/lean-upgrade.md)にあります。

## 命令

| 命令 | すること |
|---|---|
| `node igata.mjs dev` | 手元で動かす |
| `node igata.mjs check` | 型と境目を検査し、図を作り直す |
| `node igata.mjs test` | 筋書きと、いつでも成り立つことを、画面なしで確かめる |
| `node igata.mjs run 記録.json --tick 600` | 画面なしで進め、状態を文字で出す |
| `node igata.mjs shot 記録.json --tick 600 --out 絵.png` | その時点の画像を作る |
| `node igata.mjs page "tap enter; hold right 60; film 3 10"` | 実際の画面を裏で操作し、撮る |
| `node igata.mjs same 記録.json` | 再生が完全に一致するか確かめる |
| `node igata.mjs bench --set maxFoes=10000,spawnCount=200,spawnEvery=1` | 計算時間を測る |
| `node igata.mjs dist` | 公開できる形を `dist/` に作る |

記録は、画面の「記録を保存」で、ゲームの `replays/` に入ります。省くと、`--hold` のボタンを押し続けます。

`page` は、画面なしのEdgeかChromeで開発用の画面を開きます。つまみ、エラー表示、モデルの図(`open /model.html`)も撮れます。書ける操作は `node igata.mjs` で出ます。

- 絵は `.igata/page/` に入り、次に動かすと消えます。残すなら `--out` で場所を変えます。
- ブラウザのエラーと、コンソールへの出力も出します。エラーがあれば失敗で終わります。
- 1ステップずつ進めるので、同じ操作なら同じ絵になります。そのため、画面の計算時間は0のままです。

## まだできないこと

- 長いプレイの途中で状態の型を変えると、最初から再生します。新しい型へ移す変換はありません。
- 記録に、途中で動かしたつまみの履歴は残りません。
- 処理の順番の図と、変更前後を比べる図はありません。
- `machine` と同じファイルの中では、図に載らない形で状態を作れます。`check` が見つけて知らせます。

図の配置に[dagre](https://github.com/dagrejs/dagre)(MIT)を使っています。
