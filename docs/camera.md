# カメラの書き方

`Camera` は、画面の真ん中に来る世界の位置(`focus`)と拡大(`zoom`)を持つ値。

```lean
through b.camera do
  drawRocks
  for u in units do if b.camera.sees u.pos 24 then drawUnit u
drawHud b
```

`through` の中だけが世界の座標になる。外と `Ui` は、いつも画面の座標で描く。

| 書き方 | すること |
|---|---|
| `Draw.through camera do …` | 中の絵を、カメラを通して描く |
| `camera.toWorld 場所`、`camera.toScreen 位置` | 画面の上の位置(`OnScreen`)と世界の位置(`Vec2`)を直す |
| `camera.sees 位置 余白` | 画面に入るか |
| `camera.shown` | 映っている世界の範囲(`Area`) |
| `camera.within 範囲` | 範囲の外を映さない所へ寄せる |
| `camera.follow 相手 (x := …) (y := …)` | 1ステップ分、相手を追う。`Pull` の `rate` は1ステップで縮める差の割合、`slack` は動かずに済ます幅 |

枠が画面の一部を覆うゲームは、世界が見えている画面の範囲を `shown` と `within` に渡す。見本は `games/toride/Game/Hand.lean` の `window`。

## 置き場所

| カメラ | 置く所 | 見本 |
|---|---|---|
| 規則の値から決まる | どこにも持たず、関数で作る | `games/mure/Game/Look.lean` の `eyeOn` |
| 前の位置から遅れて追い、見た目だけに効く | 演出 | `games/pyon/Game/Effects.lean` の `eye` |
| プレイヤーが動かす、または指した場所を世界の位置に直す | 規則。持つのは前の値から決まる分だけで、つまみや枠を合わせた `Camera` は関数で作る | `games/toride/Game/Hand.lean` と `games/bunnage/Game/Hand.lean` の `Battle.camera` |

規則は演出を受け取らないので、演出のカメラでは `toWorld` を使えない。
