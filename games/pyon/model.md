# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### バッタ(Hopper)

```mermaid
stateDiagram-v2
  Game_Hopper_Crouching : 溜めている
  Game_Hopper_Leaping : 跳んでいる
  [*] --> Game_Hopper_Crouching : 現れる
  Game_Hopper_Crouching --> Game_Hopper_Crouching : 溜める
  Game_Hopper_Crouching --> Game_Hopper_Leaping : 溜める
  Game_Hopper_Leaping --> Game_Hopper_Leaping : 飛ぶ
  Game_Hopper_Leaping --> Game_Hopper_Crouching : 着地して向き直る
```

### カエル(Frog)

```mermaid
stateDiagram-v2
  Game_Frog_Standing : 立っている
  Game_Frog_Rising : 上がっている
  Game_Frog_Falling : 落ちている
  [*] --> Game_Frog_Falling : 現れる
  Game_Frog_Standing --> Game_Frog_Standing : 立ち続ける
  Game_Frog_Standing --> Game_Frog_Rising : 跳ぶ
  Game_Frog_Standing --> Game_Frog_Rising : はね返る
  Game_Frog_Standing --> Game_Frog_Falling : 足を踏み外す
  Game_Frog_Rising --> Game_Frog_Rising : 上がる
  Game_Frog_Rising --> Game_Frog_Falling : 上がる
  Game_Frog_Rising --> Game_Frog_Falling : 頭をぶつける
  Game_Frog_Falling --> Game_Frog_Falling : 落ちる
  Game_Frog_Falling --> Game_Frog_Rising : 踏み外した直後に跳ぶ
  Game_Frog_Falling --> Game_Frog_Standing : 着地する
  Game_Frog_Falling --> Game_Frog_Rising : はね返る
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Choosing : 道のりを選ぶ
  Game_Phase_Playing : 進んでいる
  Game_Phase_Fainted : 気絶している
  Game_Phase_Arrived : 池で喜ぶ
  Game_Phase_Cleared : 成績を見る
  [*] --> Game_Phase_Choosing : 起動
  Game_Phase_Choosing --> Game_Phase_Choosing : 選択中を動かす
  Game_Phase_Choosing --> Game_Phase_Playing : 出発する
  Game_Phase_Playing --> Game_Phase_Playing : 1ステップ進む
  Game_Phase_Playing --> Game_Phase_Fainted : 1ステップ進む
  Game_Phase_Playing --> Game_Phase_Arrived : 1ステップ進む
  Game_Phase_Playing --> Game_Phase_Choosing : 道のりを選びに戻る
  Game_Phase_Fainted --> Game_Phase_Fainted : 起き上がる
  Game_Phase_Fainted --> Game_Phase_Playing : 起き上がる
  Game_Phase_Arrived --> Game_Phase_Arrived : 喜び終わる
  Game_Phase_Arrived --> Game_Phase_Cleared : 喜び終わる
  Game_Phase_Cleared --> Game_Phase_Playing : 次の道のりか、もう一度
  Game_Phase_Cleared --> Game_Phase_Choosing : 道のりを選びに戻る
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 走る(run) | `Vec2` | 矢印<br>WASD<br>指でずらす |
| 跳ぶ(jump) | `Option Holding` | Space<br>Z<br>K<br>右側にふれる |
| 道のりをえらぶ(leave) | `Bool` | Esc |

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | カエルの立っている<br>カエルの上がっている<br>カエルの落ちている<br>てんとう虫<br>バッタの溜めている<br>バッタの跳んでいる |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 場面の気絶している<br>場面の池で喜ぶ<br>バッタの溜めている |
| 走る(Runner) | 向き: `Side`<br>横の速さ: `Float` | 行きたい向きへ速さを変える<br>壁で止まる | カエルの立っている<br>カエルの上がっている<br>カエルの落ちている |

## 段と規則

### 1ステップ(stepTrip)

```mermaid
flowchart TD
  start([始まり]) -- "Action" --> Game_move["カエルが動く"]
  start([始まり]) -- "Trip" --> Game_move["カエルが動く"]
  start([始まり]) -- "Trip" --> Game_crawl["虫が動く"]
  start([始まり]) -- "Trip" --> Game_meet["触れる"]
  Game_move["カエルが動く"] -- "Moved" --> Game_meet["触れる"]
  Game_crawl["虫が動く"] -- "Swarm" --> Game_meet["触れる"]
  start([始まり]) -- "Trip" --> Game_judge["決まる"]
  Game_move["カエルが動く"] -- "Moved" --> Game_judge["決まる"]
  Game_meet["触れる"] -- "Met" --> Game_judge["決まる"]
  Game_move["カエルが動く"] -- "Moved" --> Game_signal["知らせる"]
  Game_meet["触れる"] -- "Met" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Outcome" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Album["これまでの成績"]
  class Game_Effects["演出"]
  class Game_Phase_Choosing["道のりを選ぶ"]
  class Game_Phase_Playing["進んでいる"]
  class Game_Phase_Fainted["気絶している"]
  class Game_Phase_Arrived["池で喜ぶ"]
  class Game_Phase_Cleared["成績を見る"]
  class Game_Best["道のりごとの一番良い成績"]
  class Game_Squashed["つぶれた虫"]
  class Game_Spot["升"]
  class Game_Trip["道の途中"]
  class Game_Score["着いた時の成績"]
  class Game_Species["虫の種類"]
  class Game_Frog["カエル"]
  class Game_Bug["虫"]
  class Game_Frog_Standing["立っている"]
  class Game_Frog_Rising["上がっている"]
  class Game_Frog_Falling["落ちている"]
  class Game_Ladybug["てんとう虫"]
  class Game_Hopper["バッタ"]
  class Game_Side["左右"]
  class Game_Footing["立っている物"]
  class Game_Leap["跳び方"]
  class Game_Hopper_Crouching["溜めている"]
  class Game_Hopper_Leaping["跳んでいる"]
  class Game_Lift["動く葉"]
  class Game_Axis["動く向き"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Album : これまでの成績
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Choosing
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Fainted
  Game_Phase *-- "1" Game_Phase_Arrived
  Game_Phase *-- "1" Game_Phase_Cleared
  Game_Album *-- "0..1" Game_Best : 道のりごとの成績
  Game_Effects *-- "*" Game_Squashed : つぶれた虫
  Game_Effects *-- "*" Game_Spot : 集めたしずく、咲いた花
  Game_Phase_Playing *-- "1" Game_Trip : 道の途中
  Game_Phase_Fainted *-- "1" Game_Trip : 止まっている道の途中
  Game_Phase_Arrived *-- "1" Game_Trip : 着いた時の様子
  Game_Phase_Cleared *-- "1" Game_Score : 成績
  Game_Squashed *-- "1" Game_Species : 虫の種類
  Game_Trip *-- "1" Game_Frog : カエル
  Game_Trip *-- "*" Game_Bug : 虫
  Game_Trip *-- "*" Game_Spot : 残りのしずく
  Game_Trip *-- "1" Game_Spot : 戻る所
  Game_Frog *-- "1" Game_Frog_Standing
  Game_Frog *-- "1" Game_Frog_Rising
  Game_Frog *-- "1" Game_Frog_Falling
  Game_Bug *-- "1" Game_Ladybug
  Game_Bug *-- "1" Game_Hopper
  Game_Frog_Standing *-- "1" Game_Side : 向き
  Game_Frog_Standing *-- "1" Game_Footing : 立っている物
  Game_Frog_Rising *-- "1" Game_Side : 向き
  Game_Frog_Rising *-- "1" Game_Leap : 跳び方
  Game_Frog_Falling *-- "1" Game_Side : 向き
  Game_Ladybug *-- "1" Game_Side : 向き
  Game_Hopper *-- "1" Game_Hopper_Crouching
  Game_Hopper *-- "1" Game_Hopper_Leaping
  Game_Footing *-- "1" Game_Lift
  Game_Hopper_Crouching *-- "1" Game_Side : 向き
  Game_Hopper_Leaping *-- "1" Game_Side : 向き
  Game_Lift *-- "1" Game_Spot : 端の升
  Game_Lift *-- "1" Game_Axis : 動く向き
```

### 世界(World)

- 場面: `Phase`
- これまでの成績: `Album`
- 演出: `Effects`

### 場面(Phase)

- 道のりを選ぶ
- 進んでいる
- 気絶している
- 池で喜ぶ
- 成績を見る

### これまでの成績(Album)

- 道のりごとの成績: `Vector (Option Best) courseCount`

### 演出(Effects)

- 見ている所: `Camera`
- 踏み切りと着地: `Trail 14 Float`
- 土ぼこり: `Trail 18 Vec2`
- つぶれた虫: `Trail 24 Squashed`
- 集めたしずく: `Trail 22 Spot`
- 咲いた花: `Trail 40 Spot`
- 気絶したカエル: `Trail 90 Vec2`

### 道のりを選ぶ(Choosing)

- 選択中: `CourseId`

### 進んでいる(Playing)

- 道の途中: `Trip`

### 気絶している(Fainted)

- 性質: 残り時間を持つ
- 止まっている道の途中: `Trip`

### 池で喜ぶ(Arrived)

- 性質: 残り時間を持つ
- 着いた時の様子: `Trip`

### 成績を見る(Cleared)

- 道のり: `CourseId`
- 成績: `Score`

### 道のりごとの一番良い成績(Best)

- いちばん短いステップ: `Nat`
- いちばん多いしずく: `Nat`

### つぶれた虫(Squashed)

- 位置: `Vec2`
- 虫の種類: `Species`

### 升(Spot)

- 横: `Nat`
- 縦: `Nat`

### 道の途中(Trip)

- 道のり: `CourseId`
- 経過ステップ: `Nat`
- カエル: `Frog`
- 跳びたい気持ちの残り: `Option Pos`
- 虫: `List Bug`
- 残りのしずく: `List Spot`
- 戻る所: `Spot`
- 気絶した数: `Nat`

### 着いた時の成績(Score)

- かかったステップ: `Nat`
- 集めたしずく: `Nat`
- 気絶した数: `Nat`

### 虫の種類(Species)

- てんとう虫
- バッタ

### カエル(Frog)

- 立っている
- 上がっている
- 落ちている

### 虫(Bug)

- てんとう虫
- バッタ

### 立っている(Standing)

- 性質: 位置を持つ、走る
- 立っている物: `Footing`

### 上がっている(Rising)

- 性質: 位置を持つ、走る
- 上がる速さ: `Float`
- 跳び方: `Leap`

### 落ちている(Falling)

- 性質: 位置を持つ、走る
- 落ちる速さ: `Float`
- まだ跳べる残り: `Option Pos`

### てんとう虫(Ladybug)

- 性質: 位置を持つ
- 向き: `Side`

### バッタ(Hopper)

- 溜めている
- 跳んでいる

### 左右(Side)

- 左
- 右

### 立っている物(Footing)

- 地面
- 動く葉

### 跳び方(Leap)

- 自分で跳ぶ
- はね返る

### 溜めている(Crouching)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Side`

### 跳んでいる(Leaping)

- 性質: 位置を持つ
- 向き: `Side`
- 落ちる速さ: `Float`

### 動く葉(Lift)

- 端の升: `Spot`
- 動く向き: `Axis`
- 動く長さ(升): `Pos`

### 動く向き(Axis)

- 横
- 縦
