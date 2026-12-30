# Igata

Lean 4で書く、自分用の2Dブラウザゲームエンジン。始め方と構成は[README.md](README.md)。

## 優先順位

1. **ありえない状態を型で防ぐ。** 速さ、短さ、反映時間、書きやすさと衝突したら、必ずこちらを選ぶ。
2. **レビューしやすくする。** 人間は図(`games/*/model.md`)とゲームのモデルから読む。
3. **保存から画面までを短くする。** 目標は約0.1秒。規則の変更は数秒でも許容する。

## 守る設計

エンジンは `Igata/`、`host/`、`tools/`、`runtime/`、`igata.mjs`。ゲームは `games/名前/`。

- 依存はゲームからエンジンへの一方向だけ。エンジンは、特定のゲームの型、ファイル、名前を知らない。`check` が検査する。
- ゲームごとの事情でエンジンを変えない。2つ以上のゲームで必要なものだけを移す。
- ゲームのモデル(`games/mure/` なら `Traits`、`Enemy`、`Hero`、`Phase`、`Effects`、`World`、`Tuning`)は、進行、見た目、音、画面側に依存しない。`check` が検査する。
- 進行(`Step`)は純粋な計算。時計にも画面にも触れず、乱数は `Rand` だけを使う。同じシードと入力なら、必ず同じ結果になる。
- 見た目(`Look`)と音(`Hear`)は、一覧を返すだけで状態を変えない。
- 曲と鳴り続ける音(`Music`)は、世界から、いま鳴らすものの一覧を返すだけ。曲のどこを鳴らしているかは画面側が持つ。書き方は[docs/music.md](docs/music.md)。
- 状態は `machine`、種類をまたぐ性質は `trait` で書く。状態を作るのは `entry`、`transition`、フィールドの `lost` だけ。`check` が検査する。
- 1ステップは、`stage` で書いた段を `flow` に並べて作る。段は、引数で受け取ったものだけを読む。順と受け渡しは `check` が検査する。
- 攻撃など、相手に影響を与えるものは `system … in strike` に、影響を受ける側に共通する規則は `Victim` と `withstand` に足す。書き方は[docs/step.md](docs/step.md)。
- ゲーム内のUIは `Ui 操作` の値で書き、描画と判定を同じ値から作る。座標で判定しない。書き方は[docs/ui.md](docs/ui.md)。
- 遊びの操作は、ゲームの `actions` に、キーの名前ではなく操作の内容で名前を付けて並べる。規則は `Input` ではなく `Action` を受け取る。書き方は[docs/actions.md](docs/actions.md)。
- 見た目だけの動きは、経過から見え方を返す `Motion` か `Change` で書く。経過は演出(`Effects`)が持ち、`Battle` と規則には置かない。煙や破片の粒は `Spray` で書き、粒ごとの状態を持たない。書き方は[docs/motion.md](docs/motion.md)。
- 絵は、図形で描いても画像でも `Draw` にする。登場するものは、図形での描き方を付けて `pictures` に並べる。`freehand` で囲むのは、画像に替えられない図形だけにする。画像の大きさを規則に使わない。書き方は[docs/picture.md](docs/picture.md)。
- ページを閉じても残すデータは、`World` の1つのフィールドにまとめ、`saves` で指定する。規則では、保存と読み込みを扱わない。書き方は[docs/save.md](docs/save.md)。
- ゲーム世界の描画は `Draw.through camera do …` の中に書く。指した場所を世界の位置に直すカメラは規則の値だけから作り、遅れて追うだけのカメラは演出に置く。書き方は[docs/camera.md](docs/camera.md)。
- マス目で表すマップは `TileMap` で書く。マスの種類ごとの性質と描き方は、`_` でまとめずに書く。書き方は[docs/chart.md](docs/chart.md)。
- 速さのための配列や番号は `Igata/` の中に隠し、`Crowd` と `Ref` の型を通して使う。`check` が検査する。
- 型エラーを `sorry`、`partial` への逃げ、`!` 付きの取り出し、既定値で黙らせない。型かモデルを直す。既定値のほかは `check` が検査する。

## 作らないもの

GUIエディタ、他人向けの汎用機能、通信対戦。

## 未決

次は勝手に決めず、案を出して確認する。

- 性能の合格線(何体で何fps)

## 書き方

- コメントは可能な限り書かない。型とメソッド名で表す。書きたくなったら、先に名前か型を直す。
- ドキュメントに、冗長な表現と、Gitの履歴で分かるものは一切書かない。測った時間、直した内容、経緯も同じ。
- モデルと調整値の `/-- 位置 -/` は表示名で、コメントではない。短い名詞か動詞で必ず書く。`check` が検査する。

## 変更の前後

```
mise igata check                       # 型と、図の作り直し
mise igata test --game 名前            # テストシナリオと、常に成り立つべき条件
mise igata same --game 名前 --hold walk.left --tick 2600   # 再生が一致するか
```

- 規則を変えない整理では、`same` のハッシュ値が変更の前後で同じことを確認する。
- 規則を追加または変更したら、テストシナリオも追加する。型で防げることは書かない。書き方は[docs/test.md](docs/test.md)。
- モデルを変えたら、`model.md` の差分も見て、一緒にコミットする。PRの本文には `mise igata diff` の結果を貼る。
- 消したり緩めたりしたテストシナリオには、PRの本文で理由を添える。
- レビューは、1周目に `high` でPR全体を見る。2周目以降は `medium` で、前に見たコミットから後の差分だけを見る。
- PRでは、変えたゲームだけを `--game` で確認する。全ゲームの確認は、1時間ごとの定期実行(`.github/workflows/all-tests.yml`)に任せる。
- 見た目は `shot`、動きと音は `video`、`host/` と操作は `page`(出力された画像を必ず見る)、速さは `bench --game mure --set maxFoes=10000,spawnCount=200,spawnEvery=1` で確認する。
- 曲を追加または変更したら、エージェント `bgm-reviewer`(基準は[docs/bgm.md](docs/bgm.md))のレビューを受ける。
- ホットリロードの仕組み(`tools/Serve.lean`、`tools/Inside.lean`、`tools/patch.mjs`、`host/core.js` の読み込み)を変えたら、`node igata.mjs reload` が通ることを確認する。
- `tools/Serve.lean` を触る前に[docs/reload.md](docs/reload.md)、Leanのバージョンを上げる前に[docs/lean-upgrade.md](docs/lean-upgrade.md)を読む。
