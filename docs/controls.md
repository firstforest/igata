# 操作の書き方

使うキーと指の動きは、ゲームの `Game/Controls.lean` に `controls` で並べる。

```lean
/-- 操作 -/
controls Key where
  /-- 左へ -/
  left := ArrowLeft, KeyA, SwipeLeft
  /-- 一手もどす -/
  undo := KeyZ, Backspace
```

- `Key` は `left` と `undo` だけの型になる。並べていない操作は、読むと型エラーになる。
- 無い入力の名前、2つの操作に使った入力、表示名の無い操作もエラーになる。
- 表示名と入力は、画面の右の「操作」に出る。

| 入力 | いつ |
|---|---|
| `KeyA`、`Digit1`、`ArrowLeft`、`Enter`、`Space`、`Backspace`、`Escape`、`Tab`、`ShiftLeft` など | キーを押している間。数字はテンキーも含む |
| `StickLeft`、`StickRight`、`StickUp`、`StickDown` | 指を、触れた所からずらしている間。斜めは2つ |
| `SwipeLeft`、`SwipeRight`、`SwipeUp`、`SwipeDown` | 指かマウスではらった時。触れてから離すまでに1回だけ |
| `Pointer` | 指かマウスで、画面のどこかに触れている間 |

| 読み方 | 返す物 |
|---|---|
| `i.pressed .undo` | 押した瞬間か |
| `i.isDown .left` | 押しているか |
| `i.toward .left .right .up .down` | 4つの操作が指す向き |

`button` は、`Pointer` を並べなくても、指とマウスで押せる。

記録は、操作を名前で覚える。並べ替えたり足したりしても、前の記録を再生できる。消した操作は、押さなかったことになる。
