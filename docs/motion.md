# アニメーションの書き方

アニメーションは、始まってからの時間を受け取り、見え方(位置のずれ、大きさ、濃さ)を返す値。状態として保存するのは経過時間だけで、再生中のアニメーションは保存しない。実装例は `games/mure/Game/Screen.lean` の `cardIn` と、`Game/Look.lean` の `drawDying`。

```lean
def dim : Motion := Change.fade 0 1 |>.over 10
```

| 書き方 | 内容 |
|---|---|
| `Change.slide`、`.grow`、`.fade` | 始まりと終わりの値を指定した変化。`++` で組み合わせる |
| `変化.over 長さ 緩急` | 長さを決めて `Motion` にする。終わった後は最後の見え方のまま止まる |
| `動き.after 待ち` | 遅らせる |
| `動き.pose 経過` | そのときの見え方 |
| `変化.during 経過 緩急` | 寿命が決まっているものの見え方。経過は `Fin 寿命` で、長さは型から決まる |
| `Draw.posed 見え方 軸 do …` | 軸を中心に、中の描画をまとめて動かす |
| `Ui.posed 見え方 do …` | UIの部品を動かす。中のボタンは押せない |

## 経過時間の置き場所

| アニメーション | 経過時間を持つもの |
|---|---|
| 規則に関わる(溜め、突進、無敵、札を配る間) | その状態。長さも規則で決め、見た目は残り時間から計算する |
| 見方が変わった後 | 演出の `Since`(`Effects.detail`) |
| 本体が消えた後、一瞬の光 | 演出の `Trail`(`Effects.dying`、`Effects.flash`) |

## 演出を追加する

規則は、起きたことを `Cue` として返すだけ。`Effects.next` が、それを演出に変える。

```lean
/-- 倒れていく敵 -/
dying : Trail 16 Enemy.Fallen := .empty

dying := e.dying.next (cues.flatMap Cue.fallen)

for (d, age) in fx.dying do drawDying eye d age
```

| 書き方 | 内容 |
|---|---|
| `Trail 長さ 物` | 始まったものを経過と一緒に持ち、長さを過ぎたら捨てる |
| `跡.next 始まった物` | 1ステップ進めて足す。`atMost` で数の上限を決める |
| `跡.lit 名簿` | 敵の通し番号で記録した `Trail` を、敵ごとの経過に変換する |
| `Since 値` | 値が変わってからのステップ数 |

戦いが止まっている間は、演出も止まる。

## ボタンが押せる条件

- 動いているものは押せない。`Ui.posed` の中の `button` は、クリックできる範囲を持たない。
- 動き終わるまで押させない画面は、待っている間を `machine` の別の状態にし、`Ui Empty` で書く。実装例は `Phase.Dealing`。
- クリックの判定には、演出の状態を使えない。
