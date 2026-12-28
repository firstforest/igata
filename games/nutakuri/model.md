# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 塗り手(Painter)

```mermaid
stateDiagram-v2
  Game_Painter_Standing : 立っている
  Game_Painter_Submerged : 潜っている
  [*] --> Game_Painter_Standing : 現れる
  Game_Painter_Standing --> Game_Painter_Standing : 構え直す
  Game_Painter_Standing --> Game_Painter_Standing : 撃つ
  Game_Painter_Standing --> Game_Painter_Submerged : 潜る
  Game_Painter_Submerged --> Game_Painter_Standing : 浮かぶ
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 歩く(walk) | `Vec2` | WASD<br>矢印 |
| 狙う(look) | `Option OnScreen` | マウス |
| インクを撃つ(spray) | `Option Aimed` | 左クリック |
| 潜る(dive) | `Option Holding` | Space<br>ShiftLeft |
| はじめから塗る(again) | `Bool` | R |

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 飛んでいるインク<br>塗り手の立っている<br>塗り手の潜っている |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 飛んでいるインク |
| インクを持つ(Inked) | インクの残り: `Tank` | インクが戻る | 塗り手の立っている<br>塗り手の潜っている |
| 向きを持つ(Facing) | 向き: `Vec2` | 向きを変える | 塗り手の立っている<br>塗り手の潜っている |

## 段と規則

### 1ステップ(stepRound)

```mermaid
flowchart TD
  start([始まり]) -- "Action" --> Game_walk["動く"]
  start([始まり]) -- "Round" --> Game_walk["動く"]
  start([始まり]) -- "Action" --> Game_spray["撃つ"]
  start([始まり]) -- "Round" --> Game_spray["撃つ"]
  Game_walk["動く"] -- "Walked" --> Game_spray["撃つ"]
  start([始まり]) -- "Round" --> Game_fly["飛ぶ"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_fly["飛ぶ"]
  start([始まり]) -- "Round" --> Game_soak["塗る"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_soak["塗る"]
  Game_fly["飛ぶ"] -- "Flown" --> Game_soak["塗る"]
  Game_walk["動く"] -- "Walked" --> Game_signal["知らせる"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_signal["知らせる"]
  Game_fly["飛ぶ"] -- "Flown" --> Game_signal["知らせる"]
  Game_soak["塗る"] -- "Next" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Round["塗り合い"]
  class Game_Effects["演出"]
  class Game_Canvas["塗れる床"]
  class Game_Painter["塗り手"]
  class Game_Drop["飛んでいるインク"]
  class Game_Splat["落ちたインク"]
  class Game_Cell["升"]
  class Game_Painter_Standing["立っている"]
  class Game_Painter_Submerged["潜っている"]
  class Game_Side["陣営"]
  Game_World *-- "1" Game_Round : 塗り合い
  Game_World *-- "1" Game_Effects : 演出
  Game_Round *-- "1" Game_Canvas : 床
  Game_Round *-- "1" Game_Painter : 塗り手
  Game_Round *-- "*" Game_Drop : 飛んでいるインク
  Game_Effects *-- "*" Game_Splat : はねたインク
  Game_Canvas *-- "1" Game_Cell : 升目
  Game_Painter *-- "1" Game_Painter_Standing
  Game_Painter *-- "1" Game_Painter_Submerged
  Game_Drop *-- "1" Game_Side : 陣営
  Game_Splat *-- "1" Game_Side : 陣営
  Game_Cell *-- "0..1" Game_Side
```

### 世界(World)

- 乱数: `Rng`
- 塗り合い: `Round`
- 演出: `Effects`

### 塗り合い(Round)

- 経過ステップ: `Nat`
- 床: `Canvas`
- 塗り手: `Painter`
- 飛んでいるインク: `Array Drop`

### 演出(Effects)

- はねたインク: `Trail 14 Splat`
- 波紋: `Trail 26 Vec2`
- 撃った反動: `Trail 4 Unit`

### 塗れる床(Canvas)

- 升目: `TileMap cols rows Cell`

### 塗り手(Painter)

- 立っている
- 潜っている

### 飛んでいるインク(Drop)

- 性質: 位置を持つ、残り時間を持つ
- 陣営: `Side`
- 1ステップに進む分: `Vec2`
- 飛ぶ長さ: `Pos`

### 落ちたインク(Splat)

- 陣営: `Side`
- 落ちた所: `Vec2`
- 広がり: `Float`

### 升(Cell)

- 壁
- 床

### 立っている(Standing)

- 性質: 位置を持つ、インクを持つ、向きを持つ
- 次に撃てるまで: `Option Pos`

### 潜っている(Submerged)

- 性質: 位置を持つ、インクを持つ、向きを持つ

### 陣営(Side)

- 自分
- 相手
