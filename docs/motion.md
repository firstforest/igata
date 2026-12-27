# 動きの書き方

動きは、始まってからの時間を受け取り、見え方(ずれ、大きさ、濃さ)を返す値。残すのは経過だけで、再生中の動きはどこにも持たない。見本は `games/mure/Game/Screen.lean` の `cardIn` と、`Game/Look.lean` の `drawDying`。

```lean
def cardIn : Motion := Change.slide ⟨0, 60⟩ .zero ++ .grow 0.8 1 ++ .fade 0 1 |>.over cardSteps.nat .slowDown
```

| 書き方 | すること |
|---|---|
| `Change.slide`、`.grow`、`.fade` | どこからどこまで変わるか。`++` で重ねる |
| `変化.over 長さ 緩急` | 長さを決めて `Motion` にする。過ぎたら終わりの形で止まる |
| `動き.after 待ち` | 遅らせる |
| `動き.pose 経過` | その時の見え方 |
| `変化.during 経過 緩急` | 寿命のある物の見え方。経過は `Fin 寿命` で、長さは型から決まる |
| `Draw.posed 見え方 軸 do …` | 軸を中心に、中の絵をまとめて動かす |
| `Ui.moving 動き 経過 押せる時 do …` | 画面の部品を、押せる場所ごと動かす |

## 置き場所

| 動き | 経過の持ち主 |
|---|---|
| 規則に関わる(溜め、突進、無敵) | その状態。長さも進行が決め、絵は残り時間から作る |
| 画面の登場 | 演出の `Since`(`Effects.scene`) |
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

- `.onceVisible` は、見えていれば動いている間も押せる。`.onceSettled` は、止まるまで押せない。見えない物は、どちらでも押せない。
- `button` の中では `moving` を使えない。見える場所と押せる場所がずれるため。`button` を `moving` で包む。
