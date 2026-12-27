# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 指(Finger)

```mermaid
stateDiagram-v2
  Game_Finger_Up : 離れている
  Game_Finger_Down : 触れている
  Game_Finger_Swept : はらい終えた
  [*] --> Game_Finger_Up : 離す
  Game_Finger_Up --> Game_Finger_Down : 触れる
  Game_Finger_Down --> Game_Finger_Swept : はらう
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Choosing : 面を選ぶ
  Game_Phase_Playing : 解いている
  Game_Phase_Settling : 転がり終わるのを待つ
  Game_Phase_Cleared : 解けた
  Game_Phase_Lost : 玉を落とした
  [*] --> Game_Phase_Choosing : 起動
  Game_Phase_Choosing --> Game_Phase_Choosing : 選択中を動かす
  Game_Phase_Choosing --> Game_Phase_Playing : 面を始める
  Game_Phase_Playing --> Game_Phase_Playing : 指を動かす
  Game_Phase_Playing --> Game_Phase_Playing : かたむける
  Game_Phase_Playing --> Game_Phase_Settling : かたむける
  Game_Phase_Playing --> Game_Phase_Playing : 一手もどす
  Game_Phase_Playing --> Game_Phase_Playing : やりなおす
  Game_Phase_Playing --> Game_Phase_Choosing : 面を選びに戻る
  Game_Phase_Settling --> Game_Phase_Settling : 落ち着く
  Game_Phase_Settling --> Game_Phase_Cleared : 落ち着く
  Game_Phase_Settling --> Game_Phase_Lost : 落ち着く
  Game_Phase_Cleared --> Game_Phase_Playing : 次の面か、もう一度
  Game_Phase_Cleared --> Game_Phase_Choosing : 面を選びに戻る
  Game_Phase_Lost --> Game_Phase_Playing : 落とす前にもどす
  Game_Phase_Lost --> Game_Phase_Playing : やりなおす
  Game_Phase_Lost --> Game_Phase_Choosing : 面を選びに戻る
```

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす |  |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 場面の転がり終わるのを待つ |

## 段と規則

### 一手(takeTurn)

```mermaid
flowchart TD
  start([始まり]) -- "Dir" --> Game_roll["転がる"]
  start([始まり]) -- "Play" --> Game_roll["転がる"]
  start([始まり]) -- "Play" --> Game_judge["決まる"]
  Game_roll["転がる"] -- "Rolled" --> Game_judge["決まる"]
  start([始まり]) -- "Dir" --> Game_signal["知らせる"]
  Game_roll["転がる"] -- "Rolled" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Turn" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Progress["解けた面"]
  class Game_Effects["演出"]
  class Game_Phase_Choosing["面を選ぶ"]
  class Game_Phase_Playing["解いている"]
  class Game_Phase_Settling["転がり終わるのを待つ"]
  class Game_Phase_Cleared["解けた"]
  class Game_Phase_Lost["玉を落とした"]
  class Game_Slide["転がった駒"]
  class Game_Dir["向き"]
  class Game_Play["解いている途中"]
  class Game_Finger["指"]
  class Game_Board["盤"]
  class Game_Ending["終わり方"]
  class Game_Piece["駒"]
  class Game_Spot["升"]
  class Game_Fate["転がった先"]
  class Game_Puzzle["解きかけの盤"]
  class Game_Finger_Up["離れている"]
  class Game_Finger_Down["触れている"]
  class Game_Finger_Swept["はらい終えた"]
  class Game_Cell["升の中身"]
  class Game_Tint["色"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Progress : 解けた面
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Choosing
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Settling
  Game_Phase *-- "1" Game_Phase_Cleared
  Game_Phase *-- "1" Game_Phase_Lost
  Game_Effects *-- "*" Game_Slide : 転がっている駒
  Game_Effects *-- "*" Game_Dir : かたむいた盤
  Game_Phase_Playing *-- "1" Game_Play : 解いている途中
  Game_Phase_Playing *-- "1" Game_Finger : 指
  Game_Phase_Settling *-- "1" Game_Board : 終わりの盤
  Game_Phase_Settling *-- "1" Game_Ending : 終わり方
  Game_Phase_Cleared *-- "1" Game_Board : 終わりの盤
  Game_Phase_Lost *-- "1" Game_Board : 終わりの盤
  Game_Phase_Lost *-- "1" Game_Play : 落とす前
  Game_Slide *-- "1" Game_Piece : 駒
  Game_Slide *-- "1" Game_Spot : 出た升、着いた升
  Game_Slide *-- "1" Game_Fate : 転がった先
  Game_Play *-- "1" Game_Puzzle : 今の盤
  Game_Play *-- "*" Game_Puzzle : 前の盤(新しい順)
  Game_Finger *-- "1" Game_Finger_Up
  Game_Finger *-- "1" Game_Finger_Down
  Game_Finger *-- "1" Game_Finger_Swept
  Game_Board *-- "1" Game_Cell : 升目
  Game_Ending *-- "1" Game_Play
  Game_Piece *-- "1" Game_Tint
  Game_Puzzle *-- "1" Game_Board : 盤
  Game_Cell *-- "0..1" Game_Piece
  Game_Cell *-- "1" Game_Tint
```

### 世界(World)

- 場面: `Phase`
- 解けた面: `Progress`
- 演出: `Effects`

### 場面(Phase)

- 面を選ぶ
- 解いている
- 転がり終わるのを待つ
- 解けた
- 玉を落とした

### 解けた面(Progress)

- 面ごとの最少の手数: `Vector (Option Pos) levelCount`

### 演出(Effects)

- 転がっている駒: `Trail 120 Slide`
- かたむいた盤: `Trail 16 Dir`

### 面を選ぶ(Choosing)

- 選択中: `LevelId`

### 解いている(Playing)

- 解いている途中: `Play`
- 指: `Finger`

### 転がり終わるのを待つ(Settling)

- 性質: 残り時間を持つ
- 面: `LevelId`
- 終わりの盤: `Board`
- 終わり方: `Ending`

### 解けた(Cleared)

- 面: `LevelId`
- 終わりの盤: `Board`
- 手数: `Pos`

### 玉を落とした(Lost)

- 終わりの盤: `Board`
- 落とす前: `Play`

### 転がった駒(Slide)

- 駒: `Piece`
- 出た升: `Spot`
- 着いた升: `Spot`
- 転がった先: `Fate`
- 着くまで: `Pos`

### 向き(Dir)

- 左
- 右
- 上
- 下

### 解いている途中(Play)

- 面: `LevelId`
- 今の盤: `Puzzle`
- 前の盤(新しい順): `List Puzzle`

### 指(Finger)

- 離れている
- 触れている
- はらい終えた

### 盤(Board)

- 升目: `Vector Cell (cols * rows)`

### 終わり方(Ending)

- 解けた
- 玉を落とした

### 駒(Piece)

- 玉
- 岩

### 升(Spot)

- 横: `Fin cols`
- 縦: `Fin rows`

### 転がった先(Fate)

- 止まる
- 輪に入る
- 穴に落ちる

### 解きかけの盤(Puzzle)

- 盤: `Board`
- 条件: 玉が残っている: `0 < board.balls`

### 離れている(Up)

- (中身なし)

### 触れている(Down)

- 触れた所: `Vec2`

### はらい終えた(Swept)

- (中身なし)

### 升の中身(Cell)

- 壁
- 穴
- 床
- 輪

### 色(Tint)

- 青
- 赤
