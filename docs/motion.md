# アニメーションの書き方

アニメーションは、始まってからの時間を受け取り、見え方(ずれ、大きさ、濃さ)を返す値。残すのは経過だけで、再生中のアニメーションはどこにも持たない。見本は `games/mure/Game/Screen.lean` の `cardIn` と、`Game/Look.lean` の `drawDying`。

```lean
def dim : Motion := Change.fade 0 1 |>.over 10
```

| 書き方 | すること |
|---|---|
| `Change.slide`、`.grow`、`.fade` | どこからどこまで変わるか。`++` で重ねる |
| `変化.over 長さ 緩急` | 長さを決めて `Motion` にする。過ぎたら終わりの形で止まる |
| `動き.after 待ち` | 遅らせる |
| `動き.pose 経過` | その時の見え方 |
| `変化.during 経過 緩急` | 寿命のある物の見え方。経過は `Fin 寿命` で、長さは型から決まる |
| `Draw.posed 見え方 軸 do …` | 軸を中心に、中の絵をまとめて動かす |
| `Ui.posed 見え方 do …` | 画面の部品を動かす。中は押せない |

## 置き場所

| 動き | 経過の持ち主 |
|---|---|
| 規則に関わる(溜め、突進、無敵、札を配る間) | その状態。長さも進行が決め、絵は残り時間から作る |
| 見方が変わった後 | 演出の `Since`(`Effects.detail`) |
| 本体が消えた後、一瞬の光 | 演出の `Trail`(`Effects.dying`、`Effects.flash`) |

## 演出を足す

規則は、起きたことを `Cue` で出すだけ。`Effects.next` が、それを演出に変える。

```lean
/-- 倒れていく敵 -/
dying : Trail 16 Enemy.Fallen := .empty

dying := e.dying.next (cues.flatMap Cue.fallen)

for (d, age) in fx.dying do drawDying eye d age
```

| 書き方 | すること |
|---|---|
| `Trail 長さ 物` | 始まった物を経過と一緒に持ち、長さを過ぎたら捨てる |
| `跡.next 始まった物` | 1ステップ進めて足す。`atMost` で数を抑える |
| `跡.lit 名簿` | 通し番号の `Trail` を、敵ごとの経過に直す |
| `Since 値` | 値が変わってからのステップ数 |

戦いが止まっている間は、演出も止まる。

## 押せる時

- 動いている物は押せない。`Ui.posed` の中の `button` は、押す場所を持たない。
- 動き終わるまで押させない画面は、待つ間を `machine` の別の状態に分け、`Ui Empty` で書く。見本は `Phase.Dealing`。
- 押した判定は、演出を受け取らない。
