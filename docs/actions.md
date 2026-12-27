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
| `Step` | `Option Dir`。押した瞬間の1方向 | `arrows`、`wasd`、`swipe` |
| `Press` | `Bool`。押した瞬間か | `keyA`、`digit1`、`enter`、`space`、`backspace`、`escape`、`tab`、`shiftLeft`、`rightSide` など |
| `Hold` | `Option Holding`。押した瞬間は `began`、押し続けている間は `going` | `Press` と同じ |

`drag` は指を触れた所からずらしている間、`swipe` は指かマウスではらった時。どちらも、押せる部品の上から始めた時は起きない。`rightSide` は指が画面の右半分に触れている間で、使うゲームでは、右半分の指は `drag` と `swipe` にならない。数字はテンキーも含む。

- `Action` は `tilt : Option Dir` と `undo : Bool` を持つ構造になる。規則は `Input` ではなく `Action` を受け取る。
- 種類に合わない入力、無い入力、2つの操作に使った入力、表示名の無い操作は、型エラーになる。
- 表示名と入力は、画面の右の「操作」に出る。

## 画面との順

選択を動かす(矢印、WASD)と決める(Enter、Space)は、エンジンの `Ui` が持つ。ゲームの操作と同じキーでもよい。

`Action` は、画面が先に入力を見た残りとして受け取る。

```lean
match p.screen.receive i with
| .act .undo => …
| .rest action => match action.tilt with …
```

画面の無い場面では `i.withoutScreen` で受け取る。

記録は、操作を名前で覚える。並べ替えたり足したりしても、前の記録を再生できる。消した操作は、押さなかったことになる。
