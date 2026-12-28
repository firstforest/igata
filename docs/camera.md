# カメラの書き方

`Camera` は、画面の中央に表示する位置(`focus`)と拡大率(`zoom`)を持つ値。

```lean
through b.camera do
  drawRocks
  for u in units do if b.camera.sees u.pos 24 then drawUnit u
drawHud b
```

`through` の中は、ゲーム世界の座標で描画する。`through` の外と `Ui` は、常に画面の座標で描画する。

| 書き方 | 内容 |
|---|---|
| `Draw.through camera do …` | 中の内容を、カメラを通して描画する |
| `camera.toWorld 場所`、`camera.toScreen 位置` | 画面上の座標(`OnScreen`)とゲーム世界の座標(`Vec2`)を相互に変換する |
| `camera.sees 位置 余白` | 画面内に入っているか |
| `camera.shown` | 画面に映っている範囲(`Area`) |
| `camera.within 範囲` | 範囲の外が映らないようにカメラの位置を調整する |
| `camera.follow 相手 (x := …) (y := …)` | 1ステップ分、相手を追う。`Pull` の `rate` は1ステップで縮める差の割合、`slack` は相手が動いてもカメラを動かさない幅 |

UIの枠が画面の一部を覆うゲームでは、枠に隠れない範囲を `shown` と `within` に渡す。実装例は `games/toride/Game/Hand.lean` の `window`。

## 置き場所

| カメラ | 置き場所 | 実装例 |
|---|---|---|
| 規則の値から決まる | 状態として持たず、関数で作る | `games/mure/Game/Look.lean` の `eyeOn` |
| 前の位置から遅れて追い、見た目だけに影響する | 演出 | `games/pyon/Game/Effects.lean` の `eye` |
| プレイヤーが動かす、または指した場所をゲーム世界の座標に変換する | 規則。状態として持つのは前の値から決まる部分だけで、調整値や枠を反映した `Camera` は関数で作る | `games/toride/Game/Hand.lean` と `games/bunnage/Game/Hand.lean` の `Battle.camera` |

規則は演出を受け取らないので、演出のカメラでは `toWorld` を使えない。
