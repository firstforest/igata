# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 突進型の行動(Act)

```mermaid
stateDiagram-v2
  Game_Act_Approach : 追跡
  Game_Act_Windup : 構え
  Game_Act_Dash : 突進
  Game_Act_Rest : 息切れ
  [*] --> Game_Act_Approach : 動き始める
  Game_Act_Approach --> Game_Act_Approach : 間合いを計る
  Game_Act_Approach --> Game_Act_Windup : 間合いに入った
  Game_Act_Windup --> Game_Act_Windup : 力をためる
  Game_Act_Windup --> Game_Act_Dash : 走り出す
  Game_Act_Dash --> Game_Act_Dash : 走り抜ける
  Game_Act_Dash --> Game_Act_Rest : 息が切れる
  Game_Act_Rest --> Game_Act_Rest : 息を整える
  Game_Act_Rest --> Game_Act_Approach : また追う
```

### 毒吐きの行動(Spit)

```mermaid
stateDiagram-v2
  Game_Spit_Prowl : 間合い取り
  Game_Spit_Swell : ふくらみ
  [*] --> Game_Spit_Prowl : 現れる
  Game_Spit_Prowl --> Game_Spit_Prowl : 間合いを取る
  Game_Spit_Prowl --> Game_Spit_Swell : 狙いを定める
  Game_Spit_Swell --> Game_Spit_Swell : ふくらみ続ける
  Game_Spit_Swell --> Game_Spit_Prowl : 吐く
```

### 敵(Enemy)

```mermaid
stateDiagram-v2
  Game_Enemy_Alive : 生存
  Game_Enemy_Fallen : 倒れた
  [*] --> Game_Enemy_Alive : 現れる
  Game_Enemy_Alive --> Game_Enemy_Alive : 考える
  Game_Enemy_Alive --> Game_Enemy_Alive : 傷と毒に耐える
  Game_Enemy_Alive --> Game_Enemy_Fallen : 倒れる
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Title : 題名
  Game_Phase_Playing : 戦闘中
  Game_Phase_Dealing : 札を配る
  Game_Phase_Choosing : 強化を選ぶ
  Game_Phase_Over : 負け
  [*] --> Game_Phase_Title : 起動
  Game_Phase_Title --> Game_Phase_Playing : はじめる
  Game_Phase_Playing --> Game_Phase_Playing : 戦い続ける
  Game_Phase_Playing --> Game_Phase_Dealing : レベルが上がる
  Game_Phase_Playing --> Game_Phase_Over : 力尽きる
  Game_Phase_Dealing --> Game_Phase_Dealing : 配る
  Game_Phase_Dealing --> Game_Phase_Choosing : 配り終わる
  Game_Phase_Choosing --> Game_Phase_Choosing : 見方を変える
  Game_Phase_Choosing --> Game_Phase_Playing : 強化を選んだ
  Game_Phase_Over --> Game_Phase_Title : もう一度
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 歩く(walk) | `Vec2` | 矢印<br>WASD<br>指でずらす |
| 左の札を選ぶ(pickLeft) | `Bool` | 1 |
| 中の札を選ぶ(pickMiddle) | `Bool` | 2 |
| 右の札を選ぶ(pickRight) | `Bool` | 3 |

## 種類をまたぐ性質

| 性質 | 持つフィールド | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 敵の倒れた<br>主人公<br>敵の生存<br>弾<br>毒の玉<br>毒の沼<br>貫く槍<br>点いた爆弾<br>経験値の石 |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 弾<br>毒の玉<br>毒の沼<br>貫く槍<br>点いた爆弾<br>突進型の行動の構え<br>突進型の行動の突進<br>突進型の行動の息切れ<br>毒吐きの行動のふくらみ |
| 体力を持つ(Living) | 体力: `Health` | 傷と手当てを受ける | 主人公<br>敵の生存 |
| 毒を受ける(Poisonable) | 毒の残り: `Option Pos` | 毒に冒されているか<br>いまの毒から受ける傷<br>毒を1ステップ進める | 主人公<br>敵の生存 |
| 凍る(Freezable) | 凍結の残り: `Option Pos` | 凍っているか<br>凍っている間の速さ<br>凍結を1ステップ進める | 主人公<br>敵の生存 |
| 燃える(Burnable) | 炎の残り: `Option Pos` | 燃えているか<br>いまの炎から受ける傷<br>炎を1ステップ進める | 主人公<br>敵の生存 |
| 押し飛ばされる(Pushable) | 飛ばされる勢い: `Nudge` | 勢いのまま流れる分<br>勢いを1ステップ進める | 主人公<br>敵の生存 |

## 段と規則

### 1ステップ(stepBattle)

```mermaid
flowchart TD
  start([始まり]) -- "Action" --> Game_move["動く"]
  start([始まり]) -- "Battle" --> Game_move["動く"]
  Game_move["動く"] -- "Scene" --> Game_strike["当てる"]
  Game_move["動く"] -- "Scene" --> Game_suffer["受ける"]
  Game_strike["当てる"] -- "Blows" --> Game_suffer["受ける"]
  Game_move["動く"] -- "Scene" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_judge["決まる"]
  Game_turnOver["入れ替わる"] -- "Settled" --> Game_judge["決まる"]
  Game_move["動く"] -- "Scene" --> Game_signal["知らせる"]
  Game_suffer["受ける"] -- "Toll" --> Game_signal["知らせる"]
  Game_turnOver["入れ替わる"] -- "Settled" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Outcome" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Outcome" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

#### 当てる(strike)

| 規則 | 読む物 | 与える物 |
|---|---|---|
| 着弾(landing) | 着弾 | 弾を進める: 敵 ← 威力、毒の長さ、凍らせる<br>毒の玉を進める: 主人公 ← 威力 1、毒の長さ 40<br>槍を進める: 敵 ← 威力 |
| 回る刃(blades) | 経過ステップ<br>主人公<br>動く前の敵の位置 | 敵 ← 威力 |
| 体当たり(bump) | 主人公<br>動く前の敵の位置 | 主人公 ← 威力 1 |
| 雷(thunder) | 雷の通り道<br>主人公 | 敵 ← 威力 |
| 毒の沼(pools) | 場の物の毒の沼<br>敵と主人公の位置 | 敵、主人公 ← 毒の長さ 20 |
| 衝撃波(wave) | 衝撃波の届く先<br>主人公<br>動く前の敵の位置 | 敵 ← 威力 1、押し飛ばす |
| 爆発(bursts) | 爆発<br>敵と主人公の位置 | 敵、主人公 ← 威力 3、炎の長さ 30、押し飛ばす |
| 手当て(mending) | 経過ステップ<br>生きている敵<br>動く前の敵の位置 | 敵 ← 治す量 3 |

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Effects["演出"]
  class Game_Phase_Title["題名"]
  class Game_Phase_Playing["戦闘中"]
  class Game_Phase_Dealing["札を配る"]
  class Game_Phase_Choosing["強化を選ぶ"]
  class Game_Phase_Over["負け"]
  class Game_Fold["説明の開き方"]
  class Game_Enemy_Fallen["倒れた"]
  class Game_Glow["残光の形"]
  class Game_Pop["浮かぶ数字"]
  class Game_Battle["戦い"]
  class Game_Offers["強化の選択肢"]
  class Game_ViewState["強化画面の見方"]
  class Game_Body["敵の種類"]
  class Game_Hero["主人公"]
  class Game_Enemy_Alive["生存"]
  class Game_Props["場の物"]
  class Game_Upgrade["強化の種類"]
  class Game_Pick["札の位置"]
  class Game_Act["突進型の行動"]
  class Game_Spit["毒吐きの行動"]
  class Game_Health["体力"]
  class Game_Arsenal["武器の育ち具合"]
  class Game_Shot["弾"]
  class Game_Glob["毒の玉"]
  class Game_Pool["毒の沼"]
  class Game_Spear["貫く槍"]
  class Game_Fuse["点いた爆弾"]
  class Game_Gem["経験値の石"]
  class Game_Act_Approach["追跡"]
  class Game_Act_Windup["構え"]
  class Game_Act_Dash["突進"]
  class Game_Act_Rest["息切れ"]
  class Game_Spit_Prowl["間合い取り"]
  class Game_Spit_Swell["ふくらみ"]
  class Game_Aim["弾の飛び方"]
  class Game_Hit["受ける物"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Title
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Dealing
  Game_Phase *-- "1" Game_Phase_Choosing
  Game_Phase *-- "1" Game_Phase_Over
  Game_Effects *-- "1" Game_Fold : 説明を開け閉めしてから
  Game_Effects *-- "*" Game_Enemy_Fallen : 倒れていく敵
  Game_Effects *-- "*" Game_Glow : 残光
  Game_Effects *-- "*" Game_Pop : 浮かぶ数字
  Game_Phase_Playing *-- "1" Game_Battle : 戦い
  Game_Phase_Dealing *-- "1" Game_Battle : 止まっている戦い
  Game_Phase_Dealing *-- "1" Game_Offers : 選択肢
  Game_Phase_Choosing *-- "1" Game_Battle : 止まっている戦い
  Game_Phase_Choosing *-- "1" Game_Offers : 選択肢
  Game_Phase_Choosing *-- "1" Game_ViewState : 見方
  Game_Phase_Over *-- "1" Game_Battle : 最後の様子
  Game_Enemy_Fallen *-- "1" Game_Body : 倒れた種類
  Game_Battle *-- "1" Game_Hero : 主人公
  Game_Battle *-- "*" Game_Enemy_Alive : 生きている敵
  Game_Battle *-- "1" Game_Props : 場の物
  Game_Offers *-- "1" Game_Upgrade : 選択肢1、選択肢2、選択肢3
  Game_ViewState *-- "1" Game_Pick : 選択中
  Game_ViewState *-- "1" Game_Fold : 説明
  Game_Body *-- "1" Game_Act
  Game_Body *-- "1" Game_Spit
  Game_Hero *-- "1" Game_Health : 体力
  Game_Hero *-- "1" Game_Arsenal : 武器
  Game_Enemy_Alive *-- "1" Game_Health : 体力
  Game_Enemy_Alive *-- "1" Game_Body : 種類
  Game_Props *-- "*" Game_Shot : 弾
  Game_Props *-- "*" Game_Glob : 毒の玉
  Game_Props *-- "*" Game_Pool : 毒の沼
  Game_Props *-- "*" Game_Spear : 貫く槍
  Game_Props *-- "*" Game_Fuse : 点いた爆弾
  Game_Props *-- "*" Game_Gem : 経験値の石
  Game_Act *-- "1" Game_Act_Approach
  Game_Act *-- "1" Game_Act_Windup
  Game_Act *-- "1" Game_Act_Dash
  Game_Act *-- "1" Game_Act_Rest
  Game_Spit *-- "1" Game_Spit_Prowl
  Game_Spit *-- "1" Game_Spit_Swell
  Game_Shot *-- "1" Game_Aim : 飛び方
  Game_Shot *-- "1" Game_Hit : 当たった時の一撃
  Game_Spear ..> "指す" Game_Enemy_Alive : もう貫いた敵
  Game_Aim ..> "指す" Game_Enemy_Alive
```

### 世界(World)

- 乱数: `Rng`
- 場面: `Phase`
- 演出: `Effects`

### 場面(Phase)

- 題名
- 戦闘中
- 札を配る
- 強化を選ぶ
- 負け

### 演出(Effects)

- 最後に見た戦いの時刻: `Nat`
- 説明を開け閉めしてから: `Since Fold`
- 倒れていく敵: `Trail 16 Enemy.Fallen`
- 被弾の光: `Trail 5 Nat`
- 残光: `Trail 14 Glow`
- 浮かぶ数字: `Trail 28 Pop`

### 題名(Title)

- (中身なし)

### 戦闘中(Playing)

- 戦い: `Battle`

### 札を配る(Dealing)

- 配る長さ: `Pos`
- 配り始めてから: `Fin steps.val`
- 止まっている戦い: `Battle`
- 選択肢: `Offers`

### 強化を選ぶ(Choosing)

- 止まっている戦い: `Battle`
- 選択肢: `Offers`
- 見方: `ViewState`

### 負け(Over)

- 最後の様子: `Battle`

### 説明の開き方(Fold)

- 閉じている
- 開いている

### 倒れた(Fallen)

- 性質: 位置を持つ
- 倒れた種類: `Body`

### 残光の形(Glow)

- 稲妻
- 衝撃波
- 爆発
- 手当て

### 浮かぶ数字(Pop)

- 出た所: `Vec2`
- 傷の大きさ: `Nat`

### 戦い(Battle)

- 経過ステップ: `Nat`
- 主人公: `Hero`
- 名簿: `Array Nat`
- 生きている敵: `Crowd names Enemy.Alive`
- 場の物: `Props names`
- 次の通し番号: `Nat`
- 次に撃つまで: `Nat`
- 倒した数: `Nat`

### 強化の選択肢(Offers)

- 選択肢1: `Upgrade`
- 選択肢2: `Upgrade`
- 選択肢3: `Upgrade`
- 条件: 重ならない: `a ≠ b ∧ b ≠ c ∧ a ≠ c`

### 強化画面の見方(ViewState)

- 選択中: `Pick`
- 説明: `Fold`

### 敵の種類(Body)

- ザコ
- すばしこい
- 突進型
- 毒吐き
- 癒し手
- 爆弾

### 主人公(Hero)

- 性質: 位置を持つ、体力を持つ、毒を受ける、凍る、燃える、押し飛ばされる
- 向き: `Vec2`
- 無敵の残り: `Option Pos`
- レベル: `Pos`
- 経験値: `Nat`
- 武器: `Arsenal`

### 生存(Alive)

- 性質: 位置を持つ、体力を持つ、毒を受ける、凍る、燃える、押し飛ばされる
- 種類: `Body`

### 場の物(Props)

- 弾: `Array (Shot names)`
- 毒の玉: `Array Glob`
- 毒の沼: `Array Pool`
- 貫く槍: `Array (Spear names)`
- 点いた爆弾: `Array Fuse`
- 経験値の石: `Array Gem`

### 強化の種類(Upgrade)

- 弾を増やす
- 威力を上げる
- 連射を速める
- 弾に毒をぬる
- 弾で凍らせる
- 回る刃を増やす
- 傷を治す
- 雷を落とす
- 衝撃波
- 貫く槍

### 札の位置(Pick)

- 左
- 中
- 右

### 突進型の行動(Act)

- 追跡
- 構え
- 突進
- 息切れ

### 毒吐きの行動(Spit)

- 間合い取り
- ふくらみ

### 体力(Health)

- いまの体力: `Pos`
- 上限: `Pos`
- 条件: 上限を超えない: `now.val ≤ max.val`

### 武器の育ち具合(Arsenal)

- 弾の数: `Fin 9`
- 威力: `Fin 9`
- 連射: `Fin 9`
- 毒: `Bool`
- 氷: `Bool`
- 刃の数: `Fin 9`
- 雷の渡る数: `Fin 9`
- 衝撃波の強さ: `Fin 9`
- 槍の強さ: `Fin 9`

### 弾(Shot)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Vec2`
- 飛び方: `Aim names`
- 当たった時の一撃: `Hit`

### 毒の玉(Glob)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Vec2`

### 毒の沼(Pool)

- 性質: 位置を持つ、残り時間を持つ

### 貫く槍(Spear)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Vec2`
- もう貫いた敵: `Array (Ref names)`

### 点いた爆弾(Fuse)

- 性質: 位置を持つ、残り時間を持つ

### 経験値の石(Gem)

- 性質: 位置を持つ
- 経験値: `Pos`

### 追跡(Approach)

- 次に構えられるまで: `Nat`

### 構え(Windup)

- 性質: 残り時間を持つ
- 狙う向き: `Vec2`

### 突進(Dash)

- 性質: 残り時間を持つ
- 向き: `Vec2`

### 息切れ(Rest)

- 性質: 残り時間を持つ

### 間合い取り(Prowl)

- 次に吐けるまで: `Nat`

### ふくらみ(Swell)

- 性質: 残り時間を持つ
- 狙う向き: `Vec2`

### 弾の飛び方(Aim)

- 敵を追う
- まっすぐ飛ぶ

### 受ける物(Hit)

- 威力: `Nat`
- 毒の長さ(0は毒なし): `Nat`
- 凍らせる: `Bool`
- 炎の長さ(0は炎なし): `Nat`
- 治す量: `Nat`
- 押し飛ばす: `Nudge`
