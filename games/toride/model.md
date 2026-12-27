# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 働き手の仕事(Job)

```mermaid
stateDiagram-v2
  Game_Job_Idle : 手すき
  Game_Job_Walking : 歩く
  Game_Job_Heading : 鉱石へ向かう
  Game_Job_Digging : 掘る
  Game_Job_Hauling : 運ぶ
  Game_Job : どの状態からでも
  [*] --> Game_Job_Heading : 働き始める
  Game_Job --> Game_Job_Walking : 命じられて歩く
  Game_Job --> Game_Job_Heading : 命じられて掘りに行く
  Game_Job_Walking --> Game_Job_Idle : 着いた
  Game_Job_Heading --> Game_Job_Digging : 着いた
  Game_Job_Digging --> Game_Job_Digging : 掘り進める
  Game_Job_Digging --> Game_Job_Hauling : 掘り進める
  Game_Job_Hauling --> Game_Job_Heading : 納めた
```

### 兵の務め(Duty)

```mermaid
stateDiagram-v2
  Game_Duty_Guard : 守る
  Game_Duty_March : 進む
  Game_Duty_Chase : 追う
  Game_Duty : どの状態からでも
  [*] --> Game_Duty_Guard : 立つ
  Game_Duty --> Game_Duty_March : 命じられて進む
  Game_Duty_March --> Game_Duty_Guard : 着いた
  Game_Duty --> Game_Duty_Chase : 命じられて追う
  Game_Duty_Chase --> Game_Duty_Guard : 狙う敵が消える
```

### 作る所(Forge)

```mermaid
stateDiagram-v2
  Game_Forge_Cold : 休み
  Game_Forge_Working : 作っている
  [*] --> Game_Forge_Cold : 建つ
  Game_Forge_Cold --> Game_Forge_Working : 作り始める
  Game_Forge_Working --> Game_Forge_Working : 順番に加える
  Game_Forge_Working --> Game_Forge_Working : 作り進める
  Game_Forge_Working --> Game_Forge_Cold : 作り進める
```

### 囲む手(Grip)

```mermaid
stateDiagram-v2
  Game_Grip_Loose : 離している
  Game_Grip_Stretching : 囲んでいる
  [*] --> Game_Grip_Loose : 始め
  Game_Grip_Loose --> Game_Grip_Stretching : 押す
  Game_Grip_Stretching --> Game_Grip_Stretching : 広げる
  Game_Grip_Stretching --> Game_Grip_Loose : 離す
```

### 相手の考え(Rival)

```mermaid
stateDiagram-v2
  Game_Rival_Gathering : 兵を集める
  Game_Rival_Attacking : 攻めている
  [*] --> Game_Rival_Gathering : 始め
  Game_Rival_Gathering --> Game_Rival_Attacking : 攻める
  Game_Rival_Attacking --> Game_Rival_Attacking : 次に備える
  Game_Rival_Attacking --> Game_Rival_Gathering : 次に備える
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Title : 題名
  Game_Phase_Playing : 戦っている
  Game_Phase_Over : 終わり
  [*] --> Game_Phase_Title : 起動
  Game_Phase_Title --> Game_Phase_Playing : 始める
  Game_Phase_Playing --> Game_Phase_Playing : 1ステップ戦う
  Game_Phase_Playing --> Game_Phase_Over : 1ステップ戦う
  Game_Phase_Over --> Game_Phase_Title : 題名へ戻る
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 見る所を動かす(pan) | `Vec2` | 矢印<br>WASD |
| 選ぶ、囲む(select) | `Option Aimed` | 指すか触れる |
| 命じる(order) | `Option Aimed` | 右ボタン |
| 働き手を作る(trainWorker) | `Bool` | 1 |
| 剣兵を作る(trainSword) | `Bool` | 2 |
| 弓兵を作る(trainBow) | `Bool` | 3 |
| 兵をすべて選ぶ(everyone) | `Bool` | E |
| 進み方を変える(manner) | `Bool` | F |
| 選ぶのをやめる(letGo) | `Bool` | Esc |

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 倒れた駒<br>矢<br>駒 |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 相手の考えの攻めている<br>作る所の作っている<br>働き手の仕事の掘る |
| 体力を持つ(Living) | 体力: `Health` | 傷を受ける | 駒<br>とりで |
| 攻めの間を持つ(Striking) | 次に攻められるまで: `Option Pos` | 攻められるか<br>間を1ステップ進める<br>攻めて間を空ける | とりで<br>兵 |

## 段と規則

### 1ステップ(stepBattle)

```mermaid
flowchart TD
  start([始まり]) -- "Ui.Received DeskAct Action" --> Game_command["命じる"]
  start([始まり]) -- "Battle" --> Game_command["命じる"]
  Game_command["命じる"] -- "Commanded" --> Game_decide["決める"]
  Game_command["命じる"] -- "Commanded" --> Game_move["動く"]
  Game_decide["決める"] -- "Plans" --> Game_move["動く"]
  Game_move["動く"] -- "Scene" --> Game_strike["当てる"]
  Game_move["動く"] -- "Scene" --> Game_suffer["受ける"]
  Game_strike["当てる"] -- "Blows" --> Game_suffer["受ける"]
  Game_command["命じる"] -- "Commanded" --> Game_muster["入れ替わる"]
  Game_move["動く"] -- "Scene" --> Game_muster["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_muster["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_judge["決着を見る"]
  Game_muster["入れ替わる"] -- "Settled" --> Game_judge["決着を見る"]
  Game_command["命じる"] -- "Commanded" --> Game_signal["知らせる"]
  Game_move["動く"] -- "Scene" --> Game_signal["知らせる"]
  Game_suffer["受ける"] -- "Toll" --> Game_signal["知らせる"]
  Game_judge["決着を見る"] -- "Outcome" --> Game_signal["知らせる"]
  Game_judge["決着を見る"] -- "Outcome" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

#### 当てる(strike)

| 規則 | 読む物 | 与える物 |
|---|---|---|
| 矢が当たる(arrows) | 着いた矢 | 動く: 受ける軍、受ける相手、傷の大きさ |
| 剣で斬る(swords) | 振った剣 | 動く: 受ける軍、受ける相手、傷の大きさ |

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Effects["演出"]
  class Game_Phase_Title["題名"]
  class Game_Phase_Playing["戦っている"]
  class Game_Phase_Over["終わり"]
  class Game_Both["両陣営"]
  class Game_Fallen["倒れた駒"]
  class Game_Side["陣営"]
  class Game_Battle["戦い"]
  class Game_Verdict["勝ち負け"]
  class Game_Kind["作れる駒"]
  class Game_Army["軍"]
  class Game_Shot["矢"]
  class Game_Desk["手元"]
  class Game_Rival["相手の考え"]
  class Game_Arms["兵種"]
  class Game_Troop["駒"]
  class Game_Keep["とりで"]
  class Game_Mark["狙う相手"]
  class Game_Grip["囲む手"]
  class Game_Manner["進み方"]
  class Game_Rival_Gathering["兵を集める"]
  class Game_Rival_Attacking["攻めている"]
  class Game_Health["体力"]
  class Game_Role["駒の役"]
  class Game_Forge["作る所"]
  class Game_Grip_Loose["離している"]
  class Game_Grip_Stretching["囲んでいる"]
  class Game_Job["働き手の仕事"]
  class Game_Soldier["兵"]
  class Game_Forge_Cold["休み"]
  class Game_Forge_Working["作っている"]
  class Game_Job_Idle["手すき"]
  class Game_Job_Walking["歩く"]
  class Game_Job_Heading["鉱石へ向かう"]
  class Game_Job_Digging["掘る"]
  class Game_Job_Hauling["運ぶ"]
  class Game_Duty["兵の務め"]
  class Game_Way["行き先と道"]
  class Game_OreId["鉱石"]
  class Game_Duty_Guard["守る"]
  class Game_Duty_March["進む"]
  class Game_Duty_Chase["追う"]
  class Game_Tile["升"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Title
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Over
  Game_Effects *-- "1" Game_Both : 被弾の光
  Game_Effects *-- "*" Game_Fallen : 倒れていく駒
  Game_Effects *-- "*" Game_Side : とりでへの傷
  Game_Phase_Playing *-- "1" Game_Battle : 戦い
  Game_Phase_Over *-- "1" Game_Battle : 最後の様子
  Game_Phase_Over *-- "1" Game_Verdict : 勝ち負け
  Game_Fallen *-- "1" Game_Kind : 種類
  Game_Fallen *-- "1" Game_Side : 陣営
  Game_Battle *-- "1" Game_Both : 名簿、軍、放った矢
  Game_Battle *-- "1" Game_Army : 軍
  Game_Battle *-- "*" Game_Shot : 放った矢
  Game_Battle ..> "指す" Game_Troop : 選んでいる駒
  Game_Battle *-- "1" Game_Desk : 手元
  Game_Battle *-- "1" Game_Rival : 相手の考え
  Game_Kind *-- "1" Game_Arms
  Game_Army *-- "*" Game_Troop : 駒
  Game_Army *-- "1" Game_Keep : とりで
  Game_Shot *-- "1" Game_Mark : 狙う相手
  Game_Desk *-- "1" Game_Grip : 囲む手
  Game_Desk *-- "1" Game_Manner : 進み方
  Game_Rival *-- "1" Game_Rival_Gathering
  Game_Rival *-- "1" Game_Rival_Attacking
  Game_Troop *-- "1" Game_Health : 体力
  Game_Troop *-- "1" Game_Role : 役
  Game_Keep *-- "1" Game_Health : 体力
  Game_Keep *-- "1" Game_Forge : 作る所
  Game_Mark ..> "指す" Game_Troop
  Game_Grip *-- "1" Game_Grip_Loose
  Game_Grip *-- "1" Game_Grip_Stretching
  Game_Role *-- "1" Game_Job
  Game_Role *-- "1" Game_Soldier
  Game_Forge *-- "1" Game_Forge_Cold
  Game_Forge *-- "1" Game_Forge_Working
  Game_Job *-- "1" Game_Job_Idle
  Game_Job *-- "1" Game_Job_Walking
  Game_Job *-- "1" Game_Job_Heading
  Game_Job *-- "1" Game_Job_Digging
  Game_Job *-- "1" Game_Job_Hauling
  Game_Soldier *-- "1" Game_Arms : 兵種
  Game_Soldier *-- "1" Game_Duty : 務め
  Game_Forge_Working *-- "1" Game_Kind : 作っている物
  Game_Forge_Working *-- "*" Game_Kind : 順番待ち
  Game_Job_Walking *-- "1" Game_Way : 道
  Game_Job_Heading *-- "1" Game_OreId : 鉱石
  Game_Job_Digging *-- "1" Game_OreId : 鉱石
  Game_Job_Hauling *-- "1" Game_OreId : 鉱石
  Game_Duty *-- "1" Game_Duty_Guard
  Game_Duty *-- "1" Game_Duty_March
  Game_Duty *-- "1" Game_Duty_Chase
  Game_Way *-- "0..1" Game_Tile : 升ごとの次の升
  Game_OreId *-- "1" Game_Side : どちら側か
  Game_Duty_March *-- "1" Game_Way : 道
  Game_Duty_March *-- "1" Game_Manner : 進み方
  Game_Duty_Chase ..> "指す" Game_Troop : 狙う敵
```

### 世界(World)

- 乱数: `Rng`
- 場面: `Phase`
- 演出: `Effects`

### 場面(Phase)

- 題名
- 戦っている
- 終わり

### 演出(Effects)

- 被弾の光: `Both fun x => Trail 6 Nat`
- 倒れていく駒: `Trail 24 Fallen`
- 命じた場所: `Trail 26 Vec2`
- とりでへの傷: `Trail 10 Side`

### 題名(Title)

- (中身なし)

### 戦っている(Playing)

- 戦い: `Battle`

### 終わり(Over)

- 最後の様子: `Battle`
- 勝ち負け: `Verdict`

### 両陣営(Both)

- 自分: `f Side.mine`
- 相手: `f Side.theirs`

### 倒れた駒(Fallen)

- 性質: 位置を持つ
- 種類: `Kind`
- 陣営: `Side`

### 陣営(Side)

- 自分
- 相手

### 戦い(Battle)

- 経過ステップ: `Nat`
- 名簿: `Names`
- 軍: `Both fun side => Army (Both.get names side) (Both.get names side.other)`
- 放った矢: `Both fun side => Array (Shot (Both.get names side.other))`
- 選んでいる駒: `Array (Ref names.mine)`
- 手元: `Desk`
- 相手の考え: `Rival`
- 次の通し番号: `Nat`

### 勝ち負け(Verdict)

- 勝ち
- 負け

### 作れる駒(Kind)

- 働き手
- 兵

### 軍(Army)

- 駒: `Crowd names (Troop foes)`
- とりで: `Keep`
- たくわえ: `Nat`

### 矢(Shot)

- 性質: 位置を持つ
- 狙う相手: `Mark targets`
- 威力: `Nat`

### 手元(Desk)

- 囲む手: `Grip`
- 見ている所: `Vec2`
- 進み方: `Manner`

### 相手の考え(Rival)

- 兵を集める
- 攻めている

### 兵種(Arms)

- 剣
- 弓

### 駒(Troop)

- 性質: 位置を持つ、体力を持つ
- 役: `Role foes`

### とりで(Keep)

- 性質: 体力を持つ、攻めの間を持つ
- 作る所: `Forge`

### 狙う相手(Mark)

- 駒
- とりで

### 囲む手(Grip)

- 離している
- 囲んでいる

### 進み方(Manner)

- 戦いながら
- 急いで

### 兵を集める(Gathering)

- 攻めた回数: `Nat`

### 攻めている(Attacking)

- 性質: 残り時間を持つ
- 攻めた回数: `Nat`

### 体力(Health)

- いまの体力: `Pos`
- 上限: `Pos`
- 条件: 上限を超えない: `now.val ≤ max.val`

### 駒の役(Role)

- 働き手
- 兵

### 作る所(Forge)

- 休み
- 作っている

### 離している(Loose)

- (中身なし)

### 囲んでいる(Stretching)

- 始めの場所: `Vec2`
- 今の場所: `Vec2`

### 働き手の仕事(Job)

- 手すき
- 歩く
- 鉱石へ向かう
- 掘る
- 運ぶ

### 兵(Soldier)

- 性質: 攻めの間を持つ
- 兵種: `Arms`
- 務め: `Duty foes`

### 休み(Cold)

- (中身なし)

### 作っている(Working)

- 性質: 残り時間を持つ
- 作っている物: `Kind`
- 順番待ち: `List Kind`

### 手すき(Idle)

- (中身なし)

### 歩く(Walking)

- 道: `Way`
- 着いたとみなす近さ: `Float`

### 鉱石へ向かう(Heading)

- 鉱石: `OreId`

### 掘る(Digging)

- 性質: 残り時間を持つ
- 鉱石: `OreId`

### 運ぶ(Hauling)

- 鉱石: `OreId`
- 荷: `Pos`

### 兵の務め(Duty)

- 守る
- 進む
- 追う

### 行き先と道(Way)

- 行き先: `Vec2`
- 升ごとの次の升: `Vector (Option Tile) tileCount`

### 鉱石(OreId)

- どちら側か: `Side`
- 番号: `Fin oresPerSide`

### 守る(Guard)

- (中身なし)

### 進む(March)

- 道: `Way`
- 着いたとみなす近さ: `Float`
- 進み方: `Manner`

### 追う(Chase)

- 狙う敵: `Ref foes`

### 升(Tile)

- 横: `Fin cols`
- 縦: `Fin rows`
