# Igata

**ありえない状態を型で防ぐ**、2Dブラウザゲームエンジンです。ゲームはLean 4で書きます。GUIエディタは無く、形、色、音もコードで書きます。

## コンセプト

### 1つのモデルが、動く処理にも図にもなる

```lean
/-- 宝箱 -/
machine Chest where
  /-- 閉じている -/
  state Closed where
    /-- 中の金貨 -/
    gold : Pos
  /-- 開いている -/
  state Opened where
    /-- 中の金貨 -/
    gold : Pos
  /-- 空 -/
  state Empty
  /-- 置く -/
  entry place (gold : Pos) : Closed := { gold }
  /-- 開ける -/
  transition unlock (c : Closed) : Opened := { gold := c.gold }
  /-- 金貨を取る -/
  transition take (_o : Opened) : Empty := {}
```

- **処理:** `transition` は、ゲームが呼ぶ関数です。`chest.unlock` で宝箱が開きます。
- **型:** 閉じた宝箱への `chest.take` は、コンパイルが通りません。空の宝箱は金貨の欄を持ちません。
- **図:** 同じコードから、レビュー用の図ができます。[実際のゲームの図](games/mure/model.md)

```mermaid
stateDiagram-v2
  Closed : 閉じている
  Opened : 開いている
  Empty : 空
  [*] --> Closed : 置く
  Closed --> Opened : 開ける
  Opened --> Empty : 金貨を取る
```

### 保存すると、遊んでいる途中のまま変わる

目標は、保存から画面まで約0.1秒です。直近3秒の操作を、新しいコードでくり返し再生することもできます。

### 同じ操作なら、同じ結果になる

ゲームは、入力と乱数の種だけで決まる純粋な計算です。巻き戻し、リプレイ、画面なしのテストができます。

## 始め方(Windows)

PowerShellで実行します。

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
   | ぬたくり | `nutakuri` |
   | つぎき | `tsugiki` |

2. ブラウザで <http://localhost:5180> を開きます。

3. 終わる時は、起動したPowerShellで `Ctrl+C` を押します。

miseを使わずに入れたLeanで動かすなら、そのフォルダを環境変数 `IGATA_LEAN` に入れます。

## 試す

「むれ」を起動したまま、`games/mure/Game/` を直して保存します。

| 直す所 | 起こること |
|---|---|
| `Look.lean` の `"ちからつきた"` | 文字が変わる |
| `Settle.lean` の `d < 18` を `d < 60` に | 石を遠くで拾える |
| `Settle.lean` の `.leave f` を `.stay f` に | 倒れた敵は群れに残せず、型エラーになる |

## 構成

| 場所 | 役目 |
|---|---|
| `games/名前/` | ゲーム |
| `Igata/` | ゲームが使うLeanの部品 |
| `host/` | ブラウザ側。描画、音、記録と巻き戻し |
| `tools/`、`runtime/`、`igata.mjs` | コンパイル、wasm、命令 |

エディタでは、エンジンは `igata` フォルダを、ゲームは `games/名前/` を開きます。

### ゲームの読み方

まず `model.md` の図を見ます。

| 場所 | 役目 |
|---|---|
| `model.md` | モデルの図。画面では `/model.html` |
| `Game/Phase.lean` | 場面と、起きたことの一覧 |
| `Game/Actions.lean` | 操作 |
| `Game/Tuning.lean`、`Game/Palette.lean` | つまみ、配色 |
| `Game/Step.lean` | 1ステップの進行 |
| `Game/Effects.lean`、`Game/World.lean` | 演出、全体 |
| `Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | 押せる画面、見た目、音 |
| `Test/Rules.lean` | 筋書きと、いつでも成り立つこと |

ゲームごとのファイル: [むれ](games/mure/README.md)、[かたむき](games/katamuki/README.md)、[ぴょん](games/pyon/README.md)、[とりで](games/toride/README.md)、[ぶんなげ](games/bunnage/README.md)、[ぬたくり](games/nutakuri/README.md)、[つぎき](games/tsugiki/README.md)

## 文書

| すること | 文書 |
|---|---|
| ゲームを足す | [エンジンとの約束](docs/new-game.md) |
| 規則を書く | [モデル](docs/model.md)、[1ステップ](docs/step.md)、[操作](docs/actions.md)、[地図](docs/chart.md)、[残す物](docs/save.md) |
| 見た目と音を書く | [画面](docs/ui.md)、[色](docs/palette.md)、[動き](docs/motion.md)、[カメラ](docs/camera.md)、[曲](docs/music.md) |
| 確かめる | [命令](docs/commands.md)、[テスト](docs/test.md) |
| エンジンを直す | [反映の仕組み](docs/reload.md)、[Leanの版の上げ方](docs/lean-upgrade.md) |

## まだできないこと

- 状態の型を変えると、最初から再生します。長いプレイでは時間がかかります。
- 途中で動かしたつまみの履歴は、記録に残りません。

図の配置に[dagre](https://github.com/dagrejs/dagre)(MIT)を使っています。
