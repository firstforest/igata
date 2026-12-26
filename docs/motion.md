# 動きの書き方

動きは、始まってからの時間を受け取り、見え方(ずれ、大きさ、濃さ)を返す値。モデルに残すのは経過だけで、再生中の動きはどこにも持たない。見本は `games/mure/Game/Screen.lean` の `cardIn` と、`Game/Look.lean` の `drawDying`。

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
| 画面の登場 | 画面の状態(`Phase.Choosing` の `age`) |
| 本体が消えた後 | 消えかけの状態(`Enemy.Dying` の `age`) |

## 押せる時

- `.onceVisible` は、見えていれば動いている間も押せる。`.onceSettled` は、止まるまで押せない。見えない物は、どちらでも押せない。
- `button` の中では `moving` を使えない。見える場所と押せる場所がずれるため。`button` を `moving` で包む。
