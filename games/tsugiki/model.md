# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 敵(Enemy)

```mermaid
stateDiagram-v2
  Game_Enemy_Alive : 生存
  Game_Enemy_Fallen : 倒れた
  [*] --> Game_Enemy_Alive : 現れる
  [*] --> Game_Enemy_Alive : 部品を運んで現れる
  Game_Enemy_Alive --> Game_Enemy_Alive : 耐える
  Game_Enemy_Alive --> Game_Enemy_Fallen : 倒れる
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Tending : 木を継ぐ
  Game_Phase_Running : 戦闘中
  Game_Phase_Over : ランの終わり
  [*] --> Game_Phase_Tending : 起動
  Game_Phase_Tending --> Game_Phase_Tending : 手を変える
  Game_Phase_Tending --> Game_Phase_Tending : ページをめくる
  Game_Phase_Tending --> Game_Phase_Running : 出かける
  Game_Phase_Running --> Game_Phase_Running : 戦い続ける
  Game_Phase_Running --> Game_Phase_Over : 力尽きる
  Game_Phase_Running --> Game_Phase_Over : 切り上げる
  Game_Phase_Over --> Game_Phase_Tending : 庭へ帰る
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 歩く(walk) | `Vec2` | 矢印<br>WASD<br>指でずらす |
| 出かける(depart) | `Bool` | Enter<br>Space |
| 切り上げる(leave) | `Bool` | Esc |

## 種類をまたぐ性質

| 性質 | 持つ欄 | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 敵の倒れた<br>主人公<br>敵の生存<br>弾<br>経験値の石<br>木の実<br>落ちている部品<br>誘爆 |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 弾 |
| 体力を持つ(Living) | 体力: `Health` | 傷を受ける | 主人公<br>敵の生存 |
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
  Game_move["動く"] -- "Scene" --> Game_glean["拾う"]
  Game_suffer["受ける"] -- "Toll" --> Game_glean["拾う"]
  Game_move["動く"] -- "Scene" --> Game_flourish["育つ"]
  Game_glean["拾う"] -- "Gleaned" --> Game_flourish["育つ"]
  Game_move["動く"] -- "Scene" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_turnOver["入れ替わる"]
  Game_glean["拾う"] -- "Gleaned" --> Game_turnOver["入れ替わる"]
  Game_flourish["育つ"] -- "Growth" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_judge["決まる"]
  Game_turnOver["入れ替わる"] -- "Settled" --> Game_judge["決まる"]
  Game_move["動く"] -- "Scene" --> Game_signal["知らせる"]
  Game_suffer["受ける"] -- "Toll" --> Game_signal["知らせる"]
  Game_glean["拾う"] -- "Gleaned" --> Game_signal["知らせる"]
  Game_flourish["育つ"] -- "Growth" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Outcome" --> Game_signal["知らせる"]
  Game_judge["決まる"] -- "Outcome" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

#### 当てる(strike)

| 規則 | 読む物 | 与える物 |
|---|---|---|
| 着弾(landing) | 着弾 | 敵 ← 威力 |
| 回る刃(blades) | 経過ステップ<br>主人公<br>咲いたスキルの合計<br>動く前の敵の位置 | 敵 ← 威力 |
| 体当たり(bump) | 主人公<br>体当たりの傷<br>生きている敵<br>動く前の敵の位置 | 主人公 ← 威力 |
| 雷(thunder) | 雷の通り道<br>咲いたスキルの合計 | 敵 ← 威力 |
| 衝撃波(wave) | 衝撃波の届く先<br>咲いたスキルの合計<br>主人公<br>動く前の敵の位置 | 敵 ← 威力、押し飛ばす |
| 爆発(bursts) | いま起こる爆発<br>動く前の敵の位置 | 敵 ← 威力 |

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Kept["残す物"]
  class Game_Effects["演出"]
  class Game_Phase_Tending["木を継ぐ"]
  class Game_Phase_Running["戦闘中"]
  class Game_Phase_Over["ランの終わり"]
  class Game_Garden["庭"]
  class Game_Best["一番良い成績"]
  class Game_Enemy_Fallen["倒れた"]
  class Game_Glow["残光の形"]
  class Game_Pop["浮かぶ数字"]
  class Game_Bloom["花"]
  class Game_Part["部品"]
  class Game_Hand["手"]
  class Game_Battle["戦い"]
  class Game_Tree["木"]
  class Game_Body["敵の種類"]
  class Game_Skill["スキル"]
  class Game_Extra["経験値のほかに要る条件"]
  class Game_Spot["木の中の場所"]
  class Game_Hero["主人公"]
  class Game_Canopy["ランの中の木"]
  class Game_Enemy_Alive["生存"]
  class Game_Props["場の物"]
  class Game_Twig["枝"]
  class Game_Limb["太い枝"]
  class Game_Address["枝の中の場所"]
  class Game_Health["体力"]
  class Game_Sprig["ランの中の枝"]
  class Game_Shot["弾"]
  class Game_Gem["経験値の石"]
  class Game_Fruit["木の実"]
  class Game_Loot["落ちている部品"]
  class Game_Blast["誘爆"]
  class Game_Side["左右"]
  class Game_Lack["咲くまでに足りない物"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Kept : 残す物
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Tending
  Game_Phase *-- "1" Game_Phase_Running
  Game_Phase *-- "1" Game_Phase_Over
  Game_Kept *-- "1" Game_Garden : 庭
  Game_Kept *-- "1" Game_Best : 一番良い成績
  Game_Effects *-- "*" Game_Enemy_Fallen : 倒れていく敵
  Game_Effects *-- "*" Game_Glow : 残光
  Game_Effects *-- "*" Game_Pop : 浮かぶ数字
  Game_Effects *-- "*" Game_Bloom : 咲いた知らせ
  Game_Effects *-- "*" Game_Part : 部品を拾った知らせ
  Game_Phase_Tending *-- "1" Game_Hand : 手
  Game_Phase_Running *-- "1" Game_Battle : 戦い
  Game_Phase_Over *-- "1" Game_Battle : 最後の様子
  Game_Garden *-- "1" Game_Tree : 木
  Game_Garden *-- "*" Game_Part : 手持ちの部品
  Game_Enemy_Fallen *-- "1" Game_Body : 倒れた種類
  Game_Enemy_Fallen *-- "0..1" Game_Part : 落とす部品
  Game_Bloom *-- "1" Game_Skill : 咲いたスキル
  Game_Part *-- "1" Game_Skill : 効果
  Game_Part *-- "0..1" Game_Extra : 経験値のほかに要る条件
  Game_Hand *-- "1" Game_Part
  Game_Hand *-- "1" Game_Spot
  Game_Battle *-- "1" Game_Hero : 主人公
  Game_Battle *-- "1" Game_Canopy : ランの中の木
  Game_Battle *-- "*" Game_Enemy_Alive : 生きている敵
  Game_Battle *-- "1" Game_Props : 場の物
  Game_Battle *-- "*" Game_Part : 拾った部品
  Game_Tree *-- "1" Game_Twig : 左の枝、中の枝、右の枝
  Game_Spot *-- "1" Game_Limb : 太い枝
  Game_Spot *-- "1" Game_Address : 枝の中の場所
  Game_Hero *-- "1" Game_Health : 体力
  Game_Canopy *-- "1" Game_Sprig : 左の枝、中の枝、右の枝
  Game_Enemy_Alive *-- "1" Game_Health : 体力
  Game_Enemy_Alive *-- "1" Game_Body : 種類
  Game_Enemy_Alive *-- "0..1" Game_Part : 運んでいる部品
  Game_Props *-- "*" Game_Shot : 弾
  Game_Props *-- "*" Game_Gem : 経験値の石
  Game_Props *-- "*" Game_Fruit : 木の実
  Game_Props *-- "*" Game_Loot : 落ちている部品
  Game_Props *-- "*" Game_Blast : 次に起こる爆発
  Game_Twig *-- "1" Game_Part
  Game_Twig *-- "1" Game_Twig
  Game_Address *-- "1" Game_Side
  Game_Address *-- "1" Game_Address
  Game_Sprig *-- "1" Game_Part
  Game_Sprig *-- "1" Game_Lack
  Game_Sprig *-- "1" Game_Twig
  Game_Sprig *-- "1" Game_Sprig
  Game_Shot ..> "指す" Game_Enemy_Alive : もう当たった敵
  Game_Loot *-- "1" Game_Part : 部品
  Game_Lack *-- "0..1" Game_Extra
  Game_Lack *-- "1" Game_Extra
```

### 世界(World)

- 乱数: `Rng`
- 場面: `Phase`
- 残す物: `Kept`
- 演出: `Effects`

### 場面(Phase)

- 木を継ぐ
- 戦闘中
- ランの終わり

### 残す物(Kept)

- 庭: `Garden`
- 一番良い成績: `Best`

### 演出(Effects)

- 最後に見た戦いの時刻: `Nat`
- 倒れていく敵: `Trail 16 Enemy.Fallen`
- 被弾の光: `Trail 5 Nat`
- 残光: `Trail 14 Glow`
- 浮かぶ数字: `Trail 24 Pop`
- 咲いた知らせ: `Trail 80 Bloom`
- 部品を拾った知らせ: `Trail 120 Part`

### 木を継ぐ(Tending)

- 手: `Hand`
- 手持ちのページ: `Nat`

### 戦闘中(Running)

- 戦い: `Battle`

### ランの終わり(Over)

- 最後の様子: `Battle`

### 庭(Garden)

- 木: `Tree`
- 手持ちの部品: `List Part`

### 一番良い成績(Best)

- いちばん長いステップ: `Nat`
- いちばん多く倒した数: `Nat`

### 倒れた(Fallen)

- 性質: 位置を持つ
- 倒れた種類: `Body`
- 落とす部品: `Option Part`

### 残光の形(Glow)

- 稲妻
- 衝撃波
- 爆発

### 浮かぶ数字(Pop)

- 出た所: `Vec2`
- 傷の大きさ: `Nat`

### 花(Bloom)

- 咲いたスキル: `Skill`
- 効果の倍率: `Nat`

### 部品(Part)

- 効果: `Skill`
- 経験値のほかに要る条件: `Option Extra`

### 手(Hand)

- 空いている
- 部品を持っている
- 木の部品を見ている

### 戦い(Battle)

- 経過ステップ: `Nat`
- 主人公: `Hero`
- ランの中の木: `Canopy`
- 名簿: `Array Nat`
- 生きている敵: `Crowd names Enemy.Alive`
- 場の物: `Props names`
- 次の通し番号: `Nat`
- 次に撃つまで: `Nat`
- 倒した数: `Nat`
- 拾った部品: `Array Part`

### 木(Tree)

- 左の枝: `Twig height`
- 中の枝: `Twig height`
- 右の枝: `Twig height`

### 敵の種類(Body)

- ザコ
- すばしこい
- 大きい

### スキル(Skill)

- 弾
- 威力
- 連射
- 貫通
- 刃
- 雷
- 波
- 爆発
- 体力
- 実り
- 倍化
- 写し
- 促し

### 経験値のほかに要る条件(Extra)

- 敵を倒す
- 傷つかずにいる
- 木の実を拾う
- 立ち止まる

### 木の中の場所(Spot)

- 太い枝: `Limb`
- 枝の中の場所: `Address height`

### 主人公(Hero)

- 性質: 位置を持つ、体力を持つ、押し飛ばされる
- 向き: `Vec2`
- 無敵の残り: `Option Pos`

### ランの中の木(Canopy)

- 左の枝: `Sprig height`
- 中の枝: `Sprig height`
- 右の枝: `Sprig height`
- これまでに配った経験値: `Nat`

### 生存(Alive)

- 性質: 位置を持つ、体力を持つ、押し飛ばされる
- 種類: `Body`
- 運んでいる部品: `Option Part`

### 場の物(Props)

- 弾: `Array (Shot names)`
- 経験値の石: `Array Gem`
- 木の実: `Array Fruit`
- 落ちている部品: `Array Loot`
- 次に起こる爆発: `Array Blast`

### 枝(Twig)

- 行き止まり
- 芽
- 継いだ部品

### 太い枝(Limb)

- 左
- 中
- 右

### 枝の中の場所(Address)

- ここ
- 枝の先

### 体力(Health)

- いまの体力: `Pos`
- 上限: `Pos`
- 条件: 上限を超えない: `now.val ≤ max.val`

### ランの中の枝(Sprig)

- 部品が無い
- 解放待ち
- 咲いた

### 弾(Shot)

- 性質: 位置を持つ、残り時間を持つ
- 向き: `Vec2`
- 当たった時の威力: `Nat`
- あと何体に当たるか: `Pos`
- もう当たった敵: `Array (Ref names)`

### 経験値の石(Gem)

- 性質: 位置を持つ
- 経験値: `Pos`

### 木の実(Fruit)

- 性質: 位置を持つ

### 落ちている部品(Loot)

- 性質: 位置を持つ
- 部品: `Part`

### 誘爆(Blast)

- 性質: 位置を持つ
- 届く先: `Float`
- 威力: `Nat`

### 左右(Side)

- 左
- 右

### 咲くまでに足りない物(Lack)

- 経験値だけ
- 付いた条件だけ
- 両方
