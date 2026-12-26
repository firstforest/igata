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
  Game_Act_Windup --> Game_Act_Dash : 力をためる
  Game_Act_Dash --> Game_Act_Dash : 走り抜ける
  Game_Act_Dash --> Game_Act_Rest : 走り抜ける
  Game_Act_Rest --> Game_Act_Rest : 息を整える
  Game_Act_Rest --> Game_Act_Approach : 息を整える
```

### 敵(Enemy)

```mermaid
stateDiagram-v2
  Game_Enemy_Alive : 生存
  Game_Enemy_Dying : 死亡演出
  [*] --> Game_Enemy_Alive : 現れる
  Game_Enemy_Alive --> Game_Enemy_Alive : 突進型が考える
  Game_Enemy_Alive --> Game_Enemy_Alive : 傷と毒を受ける
  Game_Enemy_Alive --> Game_Enemy_Dying : 傷と毒を受ける
  Game_Enemy_Dying --> Game_Enemy_Dying : 消えていく
  Game_Enemy_Dying --> [*] : 消えていく
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Title : 題名
  Game_Phase_Playing : 戦闘中
  Game_Phase_Choosing : 強化を選ぶ
  Game_Phase_Over : 負け
  [*] --> Game_Phase_Title : 起動
  Game_Phase_Title --> Game_Phase_Playing : はじめる
  Game_Phase_Playing --> Game_Phase_Playing : 1ステップ戦う
  Game_Phase_Playing --> Game_Phase_Choosing : 1ステップ戦う
  Game_Phase_Playing --> Game_Phase_Over : 1ステップ戦う
  Game_Phase_Choosing --> Game_Phase_Playing : 強化を選んだ
  Game_Phase_Over --> Game_Phase_Title : もう一度
```

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 主人公<br>敵の生存<br>弾<br>敵の死亡演出<br>経験値の石<br>浮かぶ数字 |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 弾<br>敵の死亡演出<br>浮かぶ数字<br>突進型の行動の構え<br>突進型の行動の突進<br>突進型の行動の息切れ |
| 毒を受ける(Poisonable) | 毒の残り: `Option Pos` | 毒に冒されているか<br>いまの毒から受ける傷<br>毒を1ステップ進める | 敵の生存 |
| 凍る(Freezable) | 凍結の残り: `Option Pos` | 凍っているか<br>凍っている間の速さ<br>凍結を1ステップ進める | 敵の生存 |

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Phase_Title["題名"]
  class Game_Phase_Playing["戦闘中"]
  class Game_Phase_Choosing["強化を選ぶ"]
  class Game_Phase_Over["負け"]
  class Game_Battle["戦い"]
  class Game_Offers["強化の選択肢"]
  class Game_Hero["主人公"]
  class Game_Enemy_Alive["生存"]
  class Game_Shot["弾"]
  class Game_Enemy_Dying["死亡演出"]
  class Game_Gem["経験値の石"]
  class Game_Pop["浮かぶ数字"]
  class Game_Upgrade["強化の種類"]
  class Game_Health["体力"]
  class Game_Arsenal["武器の育ち具合"]
  class Game_Body["敵の種類"]
  class Game_Aim["弾の飛び方"]
  class Game_Hit["一撃の中身"]
  class Game_Act["突進型の行動"]
  class Game_Act_Approach["追跡"]
  class Game_Act_Windup["構え"]
  class Game_Act_Dash["突進"]
  class Game_Act_Rest["息切れ"]
  Game_World *-- "1" Game_Phase : 場面
  Game_Phase *-- "1" Game_Phase_Title
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Choosing
  Game_Phase *-- "1" Game_Phase_Over
  Game_Phase_Playing *-- "1" Game_Battle : 戦い
  Game_Phase_Choosing *-- "1" Game_Battle : 止まっている戦い
  Game_Phase_Choosing *-- "1" Game_Offers : 選択肢
  Game_Phase_Over *-- "1" Game_Battle : 最後の様子
  Game_Battle *-- "1" Game_Hero : 主人公
  Game_Battle *-- "*" Game_Enemy_Alive : 生きている敵
  Game_Battle *-- "*" Game_Shot : 弾
  Game_Battle *-- "*" Game_Enemy_Dying : 倒れていく敵
  Game_Battle *-- "*" Game_Gem : 経験値の石
  Game_Battle *-- "*" Game_Pop : 浮かぶ数字
  Game_Offers *-- "1" Game_Upgrade : 選択肢1、選択肢2、選択肢3
  Game_Hero *-- "1" Game_Health : 体力
  Game_Hero *-- "1" Game_Arsenal : 武器
  Game_Enemy_Alive *-- "1" Game_Body : 種類
  Game_Shot *-- "1" Game_Aim : 飛び方
  Game_Shot *-- "1" Game_Hit : 当たった時の一撃
  Game_Body *-- "1" Game_Act
  Game_Aim ..> "指す" Game_Enemy_Alive
  Game_Act *-- "1" Game_Act_Approach
  Game_Act *-- "1" Game_Act_Windup
  Game_Act *-- "1" Game_Act_Dash
  Game_Act *-- "1" Game_Act_Rest
```

### 世界(World)

- 乱数: `Rng`
- 場面: `Phase`

### 場面(Phase)

- 題名
- 戦闘中
- 強化を選ぶ
- 負け

### 題名(Title)

- (中身なし)

### 戦闘中(Playing)

- 戦い: `Battle`

### 強化を選ぶ(Choosing)

- 止まっている戦い: `Battle`
- 選択肢: `Offers`

### 負け(Over)

- 最後の様子: `Battle`

### 戦い(Battle)

- 経過ステップ: `Nat`
- 主人公: `Hero`
- 名簿: `Array Nat`
- 生きている敵: `Crowd names Enemy.Alive`
- 弾: `Array (Shot names)`
- 倒れていく敵: `Array Enemy.Dying`
- 経験値の石: `Array Gem`
- 浮かぶ数字: `Array Pop`
- 次の通し番号: `Nat`
- 次に撃つまで: `Nat`
- 倒した数: `Nat`

### 強化の選択肢(Offers)

- 選択肢1: `Upgrade`
- 選択肢2: `Upgrade`
- 選択肢3: `Upgrade`
- 条件: 重ならない: `a ≠ b ∧ b ≠ c ∧ a ≠ c`

### 主人公(Hero)

- 性質: 位置を持つ
- 向き: `Vec2`
- 体力: `Health`
- 無敵の残り: `Option Pos`
- レベル: `Pos`
- 経験値: `Nat`
- 武器: `Arsenal`

### 生存(Alive)

- 性質: 位置を持つ、毒を受ける、凍る
- 種類: `Body`
- 体力: `Pos`
- 被弾の光: `Nat`

### 弾(Shot)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Vec2`
- 飛び方: `Aim names`
- 当たった時の一撃: `Hit`

### 死亡演出(Dying)

- 性質: 位置を持つ、残り時間を持つ
- 大きかったか: `Bool`

### 経験値の石(Gem)

- 性質: 位置を持つ
- 経験値: `Pos`

### 浮かぶ数字(Pop)

- 性質: 位置を持つ、残り時間を持つ
- 傷の大きさ: `Nat`

### 強化の種類(Upgrade)

- 弾を増やす
- 威力を上げる
- 連射を速める
- 弾に毒をぬる
- 弾で凍らせる
- 回る刃を増やす
- 傷を治す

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

### 敵の種類(Body)

- ザコ
- すばしこい
- 突進型

### 弾の飛び方(Aim)

- 敵を追う
- まっすぐ飛ぶ

### 一撃の中身(Hit)

- 威力: `Nat`
- 毒を与える: `Bool`
- 凍らせる: `Bool`

### 突進型の行動(Act)

- 追跡
- 構え
- 突進
- 息切れ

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
