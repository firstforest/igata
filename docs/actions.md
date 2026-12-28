# 操作の書き方

ゲームの操作は、 `Game/Actions.lean` に `actions` で並べる。名前は、キーではなく、ゲーム内での動作に合わせて付ける。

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
| `Across` | `Option LeftRight`。押している間の左右。両方押すと `none` | `Move` と同じ。上下は使わない |
| `Step` | `Option Dir`。押した瞬間の1方向 | `arrows`、`wasd`、`swipe` |
| `Press` | `Bool`。押した瞬間だけ `true` | `keyA`、`digit1`、`arrowUp`、`enter`、`space`、`backspace`、`escape`、`tab`、`shiftLeft`、`rightSide` など |
| `Hold` | `Option Holding`。押した瞬間は `began`、押し続けている間は `going` | `Press` と同じ |
| `Aim` | `Option Aimed`。押した瞬間は `began 場所`、押している間は `going 場所`。離すと `none` | `pointer`、`leftButton`、`rightButton` |
| `Hover` | `Option OnScreen`。押していなくても、マウスのある場所。画面の外にあるときと、タッチで操作しているときは `none` | `mouse` |

`drag` は、触れた位置から指をずらしている間の入力。`swipe` は、指またはマウスで素早くはらったときの入力。`rightSide` は、画面の右半分に指が触れている間の入力。`rightSide` を使うゲームでは、右半分に触れた指は `drag` と `swipe` として扱わない。どの入力も、ボタンなどの部品の上から始めた場合は発生しない。数字はテンキーも含む。`pointer` は左ボタンか指、`leftButton` と `rightButton` はマウスのボタンだけ。`pointer` は、`drag`、`swipe`、`rightSide`、`leftButton` と一緒には使えない。`leftButton` は、`swipe` とも一緒には使えない。

- `Action` は `tilt : Option Dir` と `undo : Bool` を持つ構造になる。規則は `Input` ではなく `Action` を受け取る。
- `Across` が使わない `arrowUp`、`arrowDown`、`keyW`、`keyS` は、ほかの操作に割り当てられる。
- 種類に合わない入力、存在しない入力、複数の操作への同じ入力の割り当て、表示名のない操作は、型エラーになる。
- 表示名と入力は、画面右側の「操作」に表示される。
- 1つの操作に割り当てた入力は区別しない。どれか1つを押していれば、`Hold` は続く。
- ウィンドウがフォーカスを失ったときと、タッチ操作がブラウザの操作として扱われたときは、入力を離したものとみなす。続けるには押し直す。

## 場所を指す

場所は画面上の座標で渡される。ゲーム世界の座標には、描画と同じ `Camera` で変換する。画面上の座標(`OnScreen`)とゲーム世界の座標(`Vec2`)は型が違うので、変換を忘れると型エラーになる。

```lean
match action.order with
| some (.began place) => march (camera.toWorld place)
| _ => …
```

- 画面の枠やボタンの上で押し始めたとき、`began` は発生しない。範囲選択のように押し続ける操作は、`began` で始まる状態を `machine` で定義し、その状態でない間の `going` は無視する。
- タッチには別の操作を割り当てるゲームでは、`leftButton` を使う。実装例は `games/bunnage/Game/Actions.lean`。
- カメラをどこに置くかは[camera.md](camera.md)。

## UIとの優先順位

UIの選択の移動(矢印、WASD)と決定(Enter、Space)は、エンジンの `Ui` が処理する。ゲームの操作に同じキーを割り当ててもよい。

入力は先にUIが処理し、残りをゲームが `Action` として受け取る。UIのボタンを押した瞬間の操作も受け取れる。

```lean
let heard := p.screen.receive i
match heard.act with
| some .leave => …
| none => stepTrip heard.rest p.trip
```

UIがキーを処理した瞬間は、同じキーに割り当てたゲームの操作は発生しない。

UIのない場面では `i.withoutScreen` で受け取る。

記録には操作の名前が保存される。操作を並べ替えたり追加したりしても、以前の記録を再生できる。削除した操作は、押さなかったものとして再生する。
