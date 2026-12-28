# 操作の書き方

遊びの操作は、ゲームの `Game/Actions.lean` に `actions` で並べる。名前は、キーではなく、ゲームの中ですることで付ける。

```lean
/-- 遊びの操作 -/
actions Action where
  /-- かたむける -/
  tilt : Step := arrows, wasd, swipe
  /-- 一手もどす -/
  undo : Press := keyZ, backspace
```

| 種類 | 規則が受け取る値 | 割り当てられる入力 |
|---|---|---|
| `Move` | `Vec2`。押している間の向き。長さは1か0 | `arrows`、`wasd`、`drag` |
| `Across` | `Option LeftRight`。押している間の左右。両方なら無い | `Move` と同じ。上下は使わない |
| `Step` | `Option Dir`。押した瞬間の1方向 | `arrows`、`wasd`、`swipe` |
| `Press` | `Bool`。押した瞬間か | `keyA`、`digit1`、`arrowUp`、`enter`、`space`、`backspace`、`escape`、`tab`、`shiftLeft`、`rightSide` など |
| `Hold` | `Option Holding`。押した瞬間は `began`、押し続けている間は `going` | `Press` と同じ |
| `Aim` | `Option Aimed`。押した瞬間は `began 場所`、押している間は `going 場所`。離すと無い | `pointer`、`leftButton`、`rightButton` |
| `Hover` | `Option OnScreen`。押していなくても、マウスのある場所。画面の外にある時と、指で遊んでいる時は無い | `mouse` |

`drag` は指を触れた所からずらしている間、`swipe` は指かマウスではらった時。`rightSide` は指が画面の右半分に触れている間で、使うゲームでは、右半分の指は `drag` と `swipe` にならない。どれも、押せる部品の上から始めた時は起きない。数字はテンキーも含む。`pointer` は左ボタンか指、`leftButton` と `rightButton` はマウスのボタンだけ。`pointer` は、`drag`、`swipe`、`rightSide`、`leftButton` と一緒には使えない。`leftButton` は、`swipe` とも一緒には使えない。

- `Action` は `tilt : Option Dir` と `undo : Bool` を持つ構造になる。規則は `Input` ではなく `Action` を受け取る。
- `Across` が使わない `arrowUp`、`arrowDown`、`keyW`、`keyS` は、ほかの操作に割り当てられる。
- 種類に合わない入力、無い入力、2つの操作に使った入力、表示名の無い操作は、型エラーになる。
- 表示名と入力は、画面の右の「操作」に出る。
- 1つの操作に割り当てた入力は区別しない。どれか1つを押していれば、`Hold` は続く。
- ウィンドウから離れた時と、指の操作をブラウザに取られた時は、離したことになる。続けるには押し直す。

## 場所を指す

場所は画面の上の位置で届く。世界の位置には、描く時と同じ `Camera` で直す。画面の上の位置(`OnScreen`)と世界の位置(`Vec2`)は型が違い、直し忘れは型エラーになる。

```lean
match action.order with
| some (.began place) => march (camera.toWorld place)
| _ => …
```

- 画面の枠やボタンの上で押し始めた時、`began` は届かない。範囲選択のような続く操作は、`began` で始まる状態を `machine` で持ち、始まっていない間の `going` は捨てる。
- 指では別の操作をするゲームは、`leftButton` を使う。見本は `games/bunnage/Game/Actions.lean`。
- カメラの置き場所は[camera.md](camera.md)。

## 画面との順

選択を動かす(矢印、WASD)と決める(Enter、Space)は、エンジンの `Ui` が持つ。ゲームの操作と同じキーでもよい。

`Action` は、画面が先に入力を見た残りとして受け取る。画面のボタンを押した瞬間も届く。

```lean
let heard := p.screen.receive i
match heard.act with
| some .leave => …
| none => stepTrip heard.rest p.trip
```

画面が使ったキーは、同じキーに割り当てた操作には、その瞬間だけ届かない。

画面の無い場面では `i.withoutScreen` で受け取る。

記録は、操作を名前で覚える。並べ替えたり足したりしても、前の記録を再生できる。消した操作は、押さなかったことになる。
