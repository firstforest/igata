# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 塗り手(Painter)

```mermaid
stateDiagram-v2
  Game_Painter_Standing : 立っている
  Game_Painter_Submerged : 潜っている
  Game_Painter_Burst : はじけている
  [*] --> Game_Painter_Standing : 現れる
  Game_Painter_Standing --> Game_Painter_Standing : 撃つ
  Game_Painter_Standing --> Game_Painter_Standing : インクを浴びる
  Game_Painter_Standing --> Game_Painter_Burst : はじける
  Game_Painter_Standing --> Game_Painter_Submerged : 潜る
  Game_Painter_Submerged --> Game_Painter_Standing : 浮かぶ
  Game_Painter_Burst --> Game_Painter_Burst : 戻るのを待つ
  Game_Painter_Burst --> Game_Painter_Standing : 戻る
```

### 相手の考え(Rival)

```mermaid
stateDiagram-v2
  Game_Rival_Choosing : 行き先を選ぶ
  Game_Rival_Heading : 塗りに行く
  Game_Rival_Resting : 潜って休む
  Game_Rival_Hunting : 狙い撃つ
  Game_Rival : どの状態からでも
  [*] --> Game_Rival_Choosing : 始め
  Game_Rival_Choosing --> Game_Rival_Heading : 行き先を決める
  Game_Rival_Choosing --> Game_Rival_Resting : 休む
  Game_Rival_Heading --> Game_Rival_Heading : 進み続ける
  Game_Rival_Heading --> Game_Rival_Choosing : 選び直す
  Game_Rival_Heading --> Game_Rival_Hunting : 撃ち返す
  Game_Rival_Choosing --> Game_Rival_Hunting : 狙い始める
  Game_Rival_Hunting --> Game_Rival_Hunting : 狙い続ける
  Game_Rival_Hunting --> Game_Rival_Choosing : あきらめる
  Game_Rival --> Game_Rival_Choosing : 考え直す
  Game_Rival_Resting --> Game_Rival_Resting : 休み続ける
  Game_Rival_Resting --> Game_Rival_Choosing : 休み終わる
```

### 引き金(Trigger)

```mermaid
stateDiagram-v2
  Game_Trigger_Released : 離している
  Game_Trigger_Pulled : 引いている
  [*] --> Game_Trigger_Released : 始め
  Game_Trigger_Released --> Game_Trigger_Pulled : 引く
  Game_Trigger_Pulled --> Game_Trigger_Released : 離す
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Title : 題名
  Game_Phase_Playing : 塗り合っている
  Game_Phase_Closing : 時間切れ
  Game_Phase_Over : 結果
  [*] --> Game_Phase_Title : 起動
  Game_Phase_Title --> Game_Phase_Playing : 始める
  Game_Phase_Playing --> Game_Phase_Playing : はじめから塗る
  Game_Phase_Playing --> Game_Phase_Playing : 塗り続ける
  Game_Phase_Playing --> Game_Phase_Closing : 時間が切れる
  Game_Phase_Closing --> Game_Phase_Closing : 待つ
  Game_Phase_Closing --> Game_Phase_Over : 結果を出す
  Game_Phase_Over --> Game_Phase_Playing : もう一度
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

| 性質 | 持つフィールド | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 飛んでいるインク<br>塗り手の立っている<br>塗り手の潜っている |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 場面の塗り合っている<br>場面の時間切れ<br>飛んでいるインク<br>塗り手のはじけている<br>相手の考えの塗りに行く<br>相手の考えの狙い撃つ |
| インクを持つ(Inked) | インクの残り: `Tank` | インクが戻る | 塗り手の立っている<br>塗り手の潜っている |
| 向きを持つ(Facing) | 向き: `Vec2` | 向きを変える | 塗り手の立っている<br>塗り手の潜っている |
| 次の1発を待つ(Reloading) | 次に撃てるまで: `Option Pos` | 構え直す | 塗り手の立っている<br>塗り手の潜っている |
| 相手のインクを浴びる(Stained) | 浴びたインク: `Stain` | 洗い落とす | 塗り手の立っている<br>塗り手の潜っている |

## 段と規則

### 1ステップ(stepRound)

```mermaid
flowchart TD
  start([始まり]) -- "Action" --> Game_decide["決める"]
  start([始まり]) -- "Round" --> Game_decide["決める"]
  Game_decide["決める"] -- "Decided" --> Game_walk["動く"]
  start([始まり]) -- "Round" --> Game_walk["動く"]
  Game_decide["決める"] -- "Decided" --> Game_spray["撃つ"]
  Game_walk["動く"] -- "Walked" --> Game_spray["撃つ"]
  start([始まり]) -- "Round" --> Game_fly["飛ぶ"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_fly["飛ぶ"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_suffer["浴びる"]
  Game_fly["飛ぶ"] -- "Flown" --> Game_suffer["浴びる"]
  start([始まり]) -- "Round" --> Game_soak["塗る"]
  Game_decide["決める"] -- "Decided" --> Game_soak["塗る"]
  Game_walk["動く"] -- "Walked" --> Game_soak["塗る"]
  Game_fly["飛ぶ"] -- "Flown" --> Game_soak["塗る"]
  Game_suffer["浴びる"] -- "Smeared" --> Game_soak["塗る"]
  start([始まり]) -- "Action" --> Game_signal["知らせる"]
  Game_walk["動く"] -- "Walked" --> Game_signal["知らせる"]
  Game_spray["撃つ"] -- "Sprayed" --> Game_signal["知らせる"]
  Game_fly["飛ぶ"] -- "Flown" --> Game_signal["知らせる"]
  Game_suffer["浴びる"] -- "Smeared" --> Game_signal["知らせる"]
  Game_soak["塗る"] -- "Next" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Effects["演出"]
  class Game_Phase_Title["題名"]
  class Game_Phase_Playing["塗り合っている"]
  class Game_Phase_Closing["時間切れ"]
  class Game_Phase_Over["結果"]
  class Game_Ring["着弾の輪"]
  class Game_Side["陣営"]
  class Game_Round["塗り合い"]
  class Game_Canvas["塗れる床"]
  class Game_Both["両陣営"]
  class Game_Painter["塗り手"]
  class Game_Trigger["引き金"]
  class Game_Rival["相手の考え"]
  class Game_Drop["飛んでいるインク"]
  class Game_Cell["升"]
  class Game_Painter_Standing["立っている"]
  class Game_Painter_Submerged["潜っている"]
  class Game_Painter_Burst["はじけている"]
  class Game_Trigger_Released["離している"]
  class Game_Trigger_Pulled["引いている"]
  class Game_Rival_Choosing["行き先を選ぶ"]
  class Game_Rival_Heading["塗りに行く"]
  class Game_Rival_Resting["潜って休む"]
  class Game_Rival_Hunting["狙い撃つ"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Title
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Closing
  Game_Phase *-- "1" Game_Phase_Over
  Game_Effects *-- "*" Game_Ring : 着弾の輪
  Game_Effects *-- "*" Game_Side : 波紋、はじけた跡、浴びた光、撃った反動
  Game_Phase_Playing *-- "1" Game_Round : 塗り合い
  Game_Phase_Closing *-- "1" Game_Round : 最後の様子
  Game_Phase_Over *-- "1" Game_Round : 最後の様子
  Game_Round *-- "1" Game_Canvas : 床
  Game_Round *-- "1" Game_Both : 塗り手
  Game_Round *-- "1" Game_Painter : 塗り手
  Game_Round *-- "1" Game_Trigger : 自分の引き金
  Game_Round *-- "1" Game_Rival : 相手の考え
  Game_Round *-- "*" Game_Drop : 飛んでいるインク
  Game_Canvas *-- "1" Game_Cell : 升目
  Game_Painter *-- "1" Game_Painter_Standing
  Game_Painter *-- "1" Game_Painter_Submerged
  Game_Painter *-- "1" Game_Painter_Burst
  Game_Trigger *-- "1" Game_Trigger_Released
  Game_Trigger *-- "1" Game_Trigger_Pulled
  Game_Rival *-- "1" Game_Rival_Choosing
  Game_Rival *-- "1" Game_Rival_Heading
  Game_Rival *-- "1" Game_Rival_Resting
  Game_Rival *-- "1" Game_Rival_Hunting
  Game_Drop *-- "1" Game_Side : 陣営
  Game_Cell *-- "0..1" Game_Side
```

### 世界(World)

- 乱数: `Rng`
- 場面: `Phase`
- 演出: `Effects`

### 場面(Phase)

- 題名
- 塗り合っている
- 時間切れ
- 結果

### 演出(Effects)

- 着弾の輪: `Trail 14 Ring`
- 波紋: `Trail 26 (Side × Vec2)`
- はじけた跡: `Trail 34 (Side × Vec2)`
- 浴びた光: `Trail 5 Side`
- 撃った反動: `Trail 4 Side`

### 題名(Title)

- (中身なし)

### 塗り合っている(Playing)

- 性質: 残り時間を持つ
- 塗り合い: `Round`

### 時間切れ(Closing)

- 性質: 残り時間を持つ
- 最後の様子: `Round`

### 結果(Over)

- 最後の様子: `Round`

### 着弾の輪(Ring)

- 真ん中: `Vec2`
- 大きさ: `Float`

### 陣営(Side)

- 自分
- 相手

### 塗り合い(Round)

- 経過ステップ: `Nat`
- 床: `Canvas`
- 塗り手: `Both fun x => Painter`
- 自分の引き金: `Trigger`
- 相手の考え: `Rival`
- 飛んでいるインク: `Array Drop`

### 塗れる床(Canvas)

- 升目: `TileMap cols rows Cell`

### 両陣営(Both)

- 自分: `f Side.mine`
- 相手: `f Side.theirs`

### 塗り手(Painter)

- 立っている
- 潜っている
- はじけている

### 引き金(Trigger)

- 離している
- 引いている

### 相手の考え(Rival)

- 行き先を選ぶ
- 塗りに行く
- 潜って休む
- 狙い撃つ

### 飛んでいるインク(Drop)

- 性質: 位置を持つ、残り時間を持つ
- 陣営: `Side`
- 1ステップに進む分: `Vec2`
- 飛ぶ長さ: `Pos`

### 升(Cell)

- 壁
- 床

### 立っている(Standing)

- 性質: 位置を持つ、インクを持つ、向きを持つ、次の1発を待つ、相手のインクを浴びる

### 潜っている(Submerged)

- 性質: 位置を持つ、インクを持つ、向きを持つ、次の1発を待つ、相手のインクを浴びる

### はじけている(Burst)

- 性質: 残り時間を持つ

### 離している(Released)

- (中身なし)

### 引いている(Pulled)

- (中身なし)

### 行き先を選ぶ(Choosing)

- (中身なし)

### 塗りに行く(Heading)

- 性質: 残り時間を持つ
- 行き先: `Vec2`

### 潜って休む(Resting)

- (中身なし)

### 狙い撃つ(Hunting)

- 性質: 残り時間を持つ
