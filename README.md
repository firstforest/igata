# Igata

ありえない状態を型で防ぐことを第一に考えた、2Dブラウザゲームエンジンです。ゲームはLean 4で書きます。GUIエディタはなく、図形、色、音もコードで表現します。自分で描いた画像に替えることもできます。

[ブラウザでゲームを遊ぶ](https://firstforest.github.io/igata/)

## コンセプト

### モデルから処理と図を作る

ゲームのルールは、状態と遷移のモデルとして書きます。たとえば宝箱は次のようになります。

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

`transition` は、ゲームの処理から呼び出す関数です。`chest.unlock` を呼ぶと、宝箱が開きます。

状態ごとに型が異なるため、閉じた宝箱から金貨を取ろうとして `chest.take` と書くと、コンパイルエラーになります。

レビュー用の図も、同じコードから自動で生成されます。実際のゲームの図は[「むれ」のモデル](games/mure/model.md)で見られます。

```mermaid
stateDiagram-v2
  Closed : 閉じている
  Opened : 開いている
  Empty : 空
  [*] --> Closed : 置く
  Closed --> Opened : 開ける
  Opened --> Empty : 金貨を取る
```

### 状態を保つホットリロード

コードを保存すると、プレイ中の状態を保ったまま画面に反映されます。反映までの時間は約0.1秒を目標にしています。直近3秒の操作を、新しいコードで繰り返し再生することもできます。

### 再現できるプレイ

ゲームの進行は、入力と乱数のシードだけで決まります。同じ操作をすれば必ず同じ結果になるので、巻き戻し、リプレイ、画面を使わないテストができます。

## 始め方(Windows)

コマンドはPowerShellで実行します。

### インストール

1. Gitと[mise](https://mise.jdx.dev/)をインストールします。miseは、igataに必要なLeanとDenoをインストールするツールです。

   ```powershell
   winget install Git.Git
   winget install jdx.mise
   ```

2. PowerShellを開き直し、miseのバージョンを確認します。

   ```powershell
   mise --version
   ```

   Leanをインストールするには `2026.11.15` 以降が必要です。それより古い場合は、`mise self-update` で更新します。

3. igataをダウンロードし、作成された `igata` フォルダに移動します。

   ```powershell
   git clone https://github.com/firstforest/igata
   cd igata
   ```

4. igataの設定ファイルをmiseで信頼済みにし、LeanとDenoをインストールします。ダウンロードサイズは合計で約700MBです。

   ```powershell
   mise trust
   mise install
   ```

### ゲームの起動

1. `igata` フォルダで、ゲームを指定して起動します。

   ```powershell
   mise igata dev --game mure
   ```

   | ゲーム | `--game` の値 |
   |---|---|
   | むれ | `mure` |
   | かたむき | `katamuki` |
   | ぴょん | `pyon` |
   | とりで | `toride` |
   | ぶんなげ | `bunnage` |
   | ぬたくり | `nutakuri` |
   | つぎき | `tsugiki` |

2. ブラウザで <http://localhost:5180> を開きます。

3. 終了するには、起動したPowerShellで `Ctrl+C` を押します。

miseを使わずにインストールしたLeanを使う場合は、そのフォルダのパスを環境変数 `IGATA_LEAN` に設定します。

## ホットリロードを試す

「むれ」を起動したまま、`games/mure/Game/` のファイルを編集して保存します。

| 編集する箇所 | 結果 |
|---|---|
| `Screen.lean` の `"ちからつきた"` を別の文字に | ゲームオーバー画面の文字が変わる |
| `Settle.lean` の `d < 18` を `d < 60` に | 石を遠くから拾えるようになる |
| `Settle.lean` の `.leave f` を `.stay f` に | 倒れた敵は群れに残せないため、型エラーになる |

## ファイル構成

| 場所 | 役割 |
|---|---|
| `games/名前/` | ゲーム |
| `Igata/` | ゲームから使うLeanのライブラリ |
| `host/` | ブラウザ側の処理。描画、音声、プレイの記録と巻き戻し |
| `tools/`、`runtime/`、`igata.mjs` | コンパイラ、wasmのランタイム、コマンド |

エディタでエンジンを編集するときは `igata` フォルダを、ゲームを編集するときは `games/名前/` を開きます。

### ゲームの読み方

最初に `model.md` の図を見ると、ゲームの全体像がつかめます。各ゲームに共通するファイルは次のとおりです。

| 場所 | 内容 |
|---|---|
| `model.md` | モデルの図。ゲームの起動中は `/model.html` でも見られる |
| `Game/Phase.lean` | 場面の状態遷移と、ゲーム内で起きる出来事の一覧 |
| `Game/Actions.lean` | 操作と入力の割り当て |
| `Game/Tuning.lean`、`Game/Palette.lean` | 調整値、配色 |
| `Game/Pictures.lean`、`pictures/` | 画像に替えられる絵と図形での描き方、画像 |
| `Game/Step.lean` | 1ステップごとの更新処理 |
| `Game/Effects.lean`、`Game/World.lean` | 演出の状態、ゲーム全体の状態 |
| `Game/Screen.lean`、`Game/Look.lean`、`Game/Hear.lean` | ゲーム内のUI、描画、音 |
| `Test/Rules.lean` | テストシナリオと、常に成り立つべき条件 |

ゲーム固有のファイルは、それぞれのREADMEで説明しています: [むれ](games/mure/README.md)、[かたむき](games/katamuki/README.md)、[ぴょん](games/pyon/README.md)、[とりで](games/toride/README.md)、[ぶんなげ](games/bunnage/README.md)、[ぬたくり](games/nutakuri/README.md)、[つぎき](games/tsugiki/README.md)

## ドキュメント

| 目的 | ドキュメント |
|---|---|
| ゲームを追加する | [ゲームの追加方法](docs/new-game.md) |
| ゲームのルールを書く | [モデル](docs/model.md)、[1ステップの処理](docs/step.md)、[操作](docs/actions.md)、[地図](docs/chart.md)、[セーブデータ](docs/save.md) |
| 見た目と音を書く | [UI](docs/ui.md)、[色](docs/palette.md)、[絵](docs/picture.md)、[アニメーション](docs/motion.md)、[カメラ](docs/camera.md)、[曲](docs/music.md)、[良いBGMの基準](docs/bgm.md) |
| 動作を確認する | [コマンド](docs/commands.md)、[テスト](docs/test.md) |
| エンジンを変更する | [ホットリロードの仕組み](docs/reload.md)、[Leanの更新方法](docs/lean-upgrade.md) |

## 制限事項

- 状態の型を変更すると、記録した操作を最初から再生し直します。プレイ時間が長いほど、反映に時間がかかります。
- プレイ中に調整値を変更しても、その履歴は記録に残りません。

モデルの図のレイアウトには[dagre](https://github.com/dagrejs/dagre)(MITライセンス)を使っています。
