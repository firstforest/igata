# モデルの図

`Game/` のコードから自動で作っています。手で直さないでください。

## 状態と遷移

### 敵の考え(Mind)

```mermaid
stateDiagram-v2
  Game_Mind_Idle : うろつく
  Game_Mind_Chase : 追う
  Game_Mind_Fetch : 石を蹴りに行く
  Game_Mind_Windup : 構える
  Game_Mind_Attack : 攻める
  Game_Mind_Dazed : 目を回す
  [*] --> Game_Mind_Idle : 現れる
  [*] --> Game_Mind_Dazed : 投げられて目を回す
  Game_Mind_Idle --> Game_Mind_Chase : 気づく
  Game_Mind_Chase --> Game_Mind_Chase : 間を計る
  Game_Mind_Chase --> Game_Mind_Idle : 見失う
  Game_Mind_Chase --> Game_Mind_Fetch : 石を見つける
  Game_Mind_Fetch --> Game_Mind_Chase : 蹴った
  Game_Mind_Fetch --> Game_Mind_Fetch : 石へ急ぐ
  Game_Mind_Fetch --> Game_Mind_Chase : 間に合わない
  Game_Mind_Fetch --> Game_Mind_Chase : あきらめる
  Game_Mind_Chase --> Game_Mind_Windup : 間合いに入った
  Game_Mind_Windup --> Game_Mind_Windup : 力をためる
  Game_Mind_Windup --> Game_Mind_Attack : 攻めかかる
  Game_Mind_Attack --> Game_Mind_Attack : 攻め続ける
  Game_Mind_Attack --> Game_Mind_Dazed : 攻め終わる
  Game_Mind_Dazed --> Game_Mind_Dazed : 目を回し続ける
  Game_Mind_Dazed --> Game_Mind_Chase : 立ち直る
  Game_Mind_Fetch --> Game_Mind_Chase : 狙う石が消える
```

### 体(Body)

```mermaid
stateDiagram-v2
  Game_Body_Prowling : 歩いている
  Game_Body_Lying : 置いてある
  Game_Body_Held : 持たれている
  Game_Body_Flying : 飛んでいる
  Game_Body_Broken : 壊れた
  [*] --> Game_Body_Prowling : 敵が現れる
  [*] --> Game_Body_Lying : 物が生える
  [*] --> Game_Body_Held : 壁が引き抜かれる
  Game_Body_Prowling --> Game_Body_Prowling : 考えて歩く
  Game_Body_Prowling --> Game_Body_Prowling : 傷に耐える
  Game_Body_Prowling --> Game_Body_Flying : 倒れて吹き飛ぶ
  Game_Body_Prowling --> Game_Body_Broken : その場で倒れる
  Game_Body_Prowling --> Game_Body_Held : 敵が掴まれる
  Game_Body_Lying --> Game_Body_Held : 物が持ち上がる
  Game_Body_Lying --> Game_Body_Flying : 蹴られる
  Game_Body_Lying --> Game_Body_Broken : 誘爆する
  Game_Body_Held --> Game_Body_Held : 持たれ続ける
  Game_Body_Held --> Game_Body_Prowling : 抜け出す
  Game_Body_Held --> Game_Body_Flying : 投げられる
  Game_Body_Flying --> Game_Body_Flying : 飛び続ける
  Game_Body_Flying --> Game_Body_Broken : 当たって砕ける
  Game_Body_Flying --> Game_Body_Prowling : 敵が落ちる
  Game_Body_Flying --> Game_Body_Lying : 物が落ちる
  Game_Body_Flying --> Game_Body_Broken : 落ちて壊れる
```

### 場面(Phase)

```mermaid
stateDiagram-v2
  Game_Phase_Title : 題名
  Game_Phase_Playing : 遊んでいる
  Game_Phase_Settling : 決着の余韻
  Game_Phase_Over : 終わり
  [*] --> Game_Phase_Title : 起動
  Game_Phase_Title --> Game_Phase_Playing : 始める
  Game_Phase_Playing --> Game_Phase_Playing : 戦い続ける
  Game_Phase_Playing --> Game_Phase_Settling : 決着がつく
  Game_Phase_Settling --> Game_Phase_Settling : 余韻にひたる
  Game_Phase_Settling --> Game_Phase_Over : 余韻が過ぎる
  Game_Phase_Over --> Game_Phase_Title : 題名へ戻る
```

## 操作

| 操作 | 受け取る値 | 入力 |
|---|---|---|
| 歩く(walk) | `Vec2` | 矢印<br>WASD<br>指でずらす |
| 掴んでいる、離して投げる(grab) | `Option Holding` | Space<br>Z<br>K<br>右側にふれる |
| 掴んでいる、離してカーソルへ投げる(click) | `Option Aimed` | 左クリック |
| 二つ目を掴む(pair) | `Bool` | X<br>J |
| 指した二つ目を掴む(pairAt) | `Option Aimed` | 右ボタン |
| 狙う(mouse) | `Option OnScreen` | マウス |
| 配色を変える(repaint) | `Bool` | C |

## 種類をまたぐ性質

| 性質 | 持つフィールド | できること | 持っている物 |
|---|---|---|---|
| 位置を持つ(Located) | 位置: `Vec2` | そこへ移る<br>いまの場所からずらす | 壊れた跡<br>落ちた所<br>爆発<br>主人公<br>体の歩いている<br>体の置いてある<br>体の飛んでいる |
| 残り時間を持つ(Timed) | 残り時間: `Pos` | 1ステップ進める | 場面の決着の余韻<br>生え直しを待つ所<br>体の飛んでいる<br>敵の考えの石を蹴りに行く<br>敵の考えの構える<br>敵の考えの攻める<br>敵の考えの目を回す |
| 体力を持つ(Living) | 体力: `Health` | 傷を受ける | 主人公<br>体の歩いている<br>体の置いてある<br>体の持たれている<br>体の飛んでいる |
| 押し飛ばされる(Pushable) | 飛ばされる勢い: `Nudge` | 勢いのまま流れる分<br>勢いを1ステップ進める | 主人公<br>体の歩いている |

## 段と規則

### 1ステップ(stepBattle)

```mermaid
flowchart TD
  start([始まり]) -- "Battle" --> Game_survey["見回す"]
  start([始まり]) -- "Action" --> Game_handle["掴む、離して投げる"]
  start([始まり]) -- "Battle" --> Game_handle["掴む、離して投げる"]
  Game_survey["見回す"] -- "Ground" --> Game_handle["掴む、離して投げる"]
  start([始まり]) -- "Battle" --> Game_move["動く"]
  Game_survey["見回す"] -- "Ground" --> Game_move["動く"]
  Game_handle["掴む、離して投げる"] -- "Handled" --> Game_move["動く"]
  Game_move["動く"] -- "Scene" --> Game_strike["当てる"]
  start([始まり]) -- "Battle" --> Game_suffer["受ける"]
  Game_move["動く"] -- "Scene" --> Game_suffer["受ける"]
  Game_strike["当てる"] -- "Blows" --> Game_suffer["受ける"]
  start([始まり]) -- "Battle" --> Game_surge["押し寄せる"]
  Game_move["動く"] -- "Scene" --> Game_surge["押し寄せる"]
  Game_suffer["受ける"] -- "Toll" --> Game_surge["押し寄せる"]
  start([始まり]) -- "Battle" --> Game_turnOver["入れ替わる"]
  Game_handle["掴む、離して投げる"] -- "Handled" --> Game_turnOver["入れ替わる"]
  Game_move["動く"] -- "Scene" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_turnOver["入れ替わる"]
  Game_surge["押し寄せる"] -- "Surge" --> Game_turnOver["入れ替わる"]
  Game_suffer["受ける"] -- "Toll" --> Game_judge["決着を見る"]
  Game_turnOver["入れ替わる"] -- "Settled" --> Game_judge["決着を見る"]
  Game_handle["掴む、離して投げる"] -- "Handled" --> Game_signal["知らせる"]
  Game_move["動く"] -- "Scene" --> Game_signal["知らせる"]
  Game_suffer["受ける"] -- "Toll" --> Game_signal["知らせる"]
  Game_turnOver["入れ替わる"] -- "Settled" --> Game_signal["知らせる"]
  Game_judge["決着を見る"] -- "Outcome" --> Game_signal["知らせる"]
  Game_judge["決着を見る"] -- "Outcome" --> finish([終わり])
  Game_signal["知らせる"] -- "Array Cue" --> finish([終わり])
```

#### 当てる(strike)

| 規則 | 読む物 | 与える物 |
|---|---|---|
| 着弾(landing) | 着弾 | 動く: (読み取れない) ← (読み取れない)<br>soar: hero ← 威力、押し飛ばす<br>soar: body ← 威力、押し飛ばす |
| 体当たり(bump) | 地面の様子<br>体<br>主人公 | hero ← 威力、押し飛ばす |
| 足踏み(stomps) | 足踏み<br>主人公 | hero ← 威力、押し飛ばす |
| 炎(breath) | 吐いた炎<br>主人公 | hero ← 威力 3 |
| 投げた風(wind) | 投げた風<br>地面の様子 | body ← 威力、押し飛ばす |
| 爆発(blasts) | 起きた爆発<br>地面の様子 | body ← 威力、押し飛ばす |

## 何が何を持つか

```mermaid
classDiagram
  class Game_World["世界"]
  class Game_Phase["場面"]
  class Game_Kept["残す物"]
  class Game_Effects["演出"]
  class Game_Phase_Title["題名"]
  class Game_Phase_Playing["遊んでいる"]
  class Game_Phase_Settling["決着の余韻"]
  class Game_Phase_Over["終わり"]
  class Game_Best["いちばん良い成績"]
  class Game_Theme["配色"]
  class Game_Blowed["当たった所"]
  class Game_Wreck["壊れた跡"]
  class Game_Landing["落ちた所"]
  class Game_Footfall["走る足"]
  class Game_Blast["爆発"]
  class Game_Spree["続けて倒した勢い"]
  class Game_Battle["戦い"]
  class Game_Verdict["勝ち負け"]
  class Game_Kind["種類"]
  class Game_Origin["出どころ"]
  class Game_Hero["主人公"]
  class Game_Body["体"]
  class Game_Sprout["生え直しを待つ所"]
  class Game_Terrain["いまの地形"]
  class Game_Aiming["投げる狙い"]
  class Game_Pull["掴もうとした押し方"]
  class Game_Tide["群れの様子"]
  class Game_Species["敵"]
  class Game_Thing["物"]
  class Game_Seed["初めに置く体"]
  class Game_Health["体力"]
  class Game_Body_Prowling["歩いている"]
  class Game_Body_Lying["置いてある"]
  class Game_Body_Held["持たれている"]
  class Game_Body_Flying["飛んでいる"]
  class Game_Body_Broken["壊れた"]
  class Game_Tile["升の地形"]
  class Game_Mind["敵の考え"]
  class Game_Cargo["手の中の物"]
  class Game_Load["掴めた重さ"]
  class Game_Trigger["離すと投げる操作"]
  class Game_Flight["飛び方"]
  class Game_Combo["二つを一緒に投げた時の技"]
  class Game_Mind_Idle["うろつく"]
  class Game_Mind_Chase["追う"]
  class Game_Mind_Fetch["石を蹴りに行く"]
  class Game_Mind_Windup["構える"]
  class Game_Mind_Attack["攻める"]
  class Game_Mind_Dazed["目を回す"]
  class Game_Blow["攻め方"]
  Game_World *-- "1" Game_Phase : 場面
  Game_World *-- "1" Game_Kept : 残す物
  Game_World *-- "1" Game_Effects : 演出
  Game_Phase *-- "1" Game_Phase_Title
  Game_Phase *-- "1" Game_Phase_Playing
  Game_Phase *-- "1" Game_Phase_Settling
  Game_Phase *-- "1" Game_Phase_Over
  Game_Kept *-- "*" Game_Best : 成績
  Game_Kept *-- "1" Game_Theme : 配色
  Game_Effects *-- "*" Game_Blowed : 受けた傷の数字
  Game_Effects *-- "*" Game_Wreck : 壊れていく物
  Game_Effects *-- "*" Game_Landing : 土ぼこり
  Game_Effects *-- "*" Game_Footfall : 足の煙
  Game_Effects *-- "*" Game_Blast : 足踏みの輪、爆発の光
  Game_Effects *-- "0..1" Game_Spree : 続けて倒した勢い
  Game_Phase_Playing *-- "1" Game_Battle : 戦い
  Game_Phase_Settling *-- "1" Game_Battle : 最後の様子
  Game_Phase_Settling *-- "1" Game_Verdict : 勝ち負け
  Game_Phase_Over *-- "1" Game_Battle : 最後の様子
  Game_Phase_Over *-- "1" Game_Verdict : 勝ち負け
  Game_Wreck *-- "1" Game_Kind : 種類
  Game_Wreck *-- "1" Game_Origin : 出どころ
  Game_Battle *-- "1" Game_Hero : 主人公
  Game_Battle *-- "*" Game_Body : 体
  Game_Battle *-- "*" Game_Sprout : 生え直し
  Game_Battle *-- "*" Game_Blast : 起きる爆発
  Game_Battle *-- "1" Game_Terrain : 地形
  Game_Battle *-- "1" Game_Aiming : 狙い
  Game_Battle *-- "0..1" Game_Pull : 投げた次に掴む押し方
  Game_Battle *-- "1" Game_Tide : 群れ
  Game_Kind *-- "1" Game_Species
  Game_Kind *-- "1" Game_Thing
  Game_Origin *-- "1" Game_Seed
  Game_Hero *-- "1" Game_Health : 体力
  Game_Body *-- "1" Game_Body_Prowling
  Game_Body *-- "1" Game_Body_Lying
  Game_Body *-- "1" Game_Body_Held
  Game_Body *-- "1" Game_Body_Flying
  Game_Body *-- "1" Game_Body_Broken
  Game_Sprout *-- "1" Game_Seed : 生える所
  Game_Terrain *-- "1" Game_Tile : 升目
  Game_Seed *-- "1" Game_Kind : 種類
  Game_Body_Prowling *-- "1" Game_Health : 体力
  Game_Body_Prowling *-- "1" Game_Species : 種類
  Game_Body_Prowling *-- "1" Game_Mind : 考え
  Game_Body_Prowling *-- "1" Game_Origin : 出どころ
  Game_Body_Lying *-- "1" Game_Health : 体力
  Game_Body_Lying *-- "1" Game_Thing : 種類
  Game_Body_Lying *-- "1" Game_Origin : 出どころ
  Game_Body_Held *-- "1" Game_Health : 体力
  Game_Body_Held *-- "1" Game_Cargo : 中身
  Game_Body_Held *-- "1" Game_Load : 掴めた重さ
  Game_Body_Held *-- "1" Game_Trigger : 離すと投げる操作
  Game_Body_Held *-- "1" Game_Origin : 出どころ
  Game_Body_Flying *-- "1" Game_Health : 体力
  Game_Body_Flying *-- "1" Game_Kind : 種類
  Game_Body_Flying *-- "1" Game_Flight : 飛び方
  Game_Body_Flying *-- "0..1" Game_Combo : 一緒に投げた技
  Game_Body_Flying ..> "指す" Game_Body : 当たった相手
  Game_Body_Flying *-- "1" Game_Origin : 出どころ
  Game_Body_Broken *-- "1" Game_Wreck : 跡
  Game_Mind *-- "1" Game_Mind_Idle
  Game_Mind *-- "1" Game_Mind_Chase
  Game_Mind *-- "1" Game_Mind_Fetch
  Game_Mind *-- "1" Game_Mind_Windup
  Game_Mind *-- "1" Game_Mind_Attack
  Game_Mind *-- "1" Game_Mind_Dazed
  Game_Cargo *-- "1" Game_Species
  Game_Cargo *-- "1" Game_Thing
  Game_Mind_Fetch ..> "指す" Game_Body : 狙う石
  Game_Mind_Windup *-- "1" Game_Blow : 攻め方
  Game_Mind_Attack *-- "1" Game_Blow : 攻め方
```

### 世界(World)

- 場面: `Phase`
- 残す物: `Kept`
- 演出: `Effects`

### 場面(Phase)

- 題名
- 遊んでいる
- 決着の余韻
- 終わり

### 残す物(Kept)

- 成績: `Records Best`
- 配色: `Theme`

### 演出(Effects)

- 前の主人公の位置: `Vec2`
- 歩いているか: `Bool`
- 被弾の光: `Trail 7 Nat`
- 重くて動かない物: `Trail 34 Nat`
- 受けた傷の数字: `Trail 34 Blowed`
- 壊れていく物: `Trail 26 Wreck`
- 土ぼこり: `Trail 22 Landing`
- 足の煙: `Trail 34 Footfall`
- 足踏みの輪: `Trail 20 Blast`
- 爆発の光: `Trail 24 Blast`
- 投げた手: `Trail 12 Nat`
- 地面の揺れ: `Trail 16 Float`
- 大きくなった: `Trail 70 Level`
- 続けて倒した勢い: `Option Spree`
- 勢いが伸びた: `Trail 10 Nat`

### 題名(Title)

- (中身なし)

### 遊んでいる(Playing)

- 戦い: `Battle`

### 決着の余韻(Settling)

- 性質: 残り時間を持つ
- 最後の様子: `Battle`
- 勝ち負け: `Verdict`

### 終わり(Over)

- 最後の様子: `Battle`
- 勝ち負け: `Verdict`

### いちばん良い成績(Best)

- 倒すまでの短いステップ: `Nat`

### 配色(Theme)

- 昼
- 夕暮れ
- 夜

### 当たった所(Blowed)

- 相手の番号: `Nat`
- 場所: `Vec2`
- 威力: `Nat`

### 壊れた跡(Wreck)

- 性質: 位置を持つ
- 種類: `Kind`
- 出どころ: `Origin`

### 落ちた所(Landing)

- 性質: 位置を持つ
- 体の大きさ: `Float`

### 走る足(Footfall)

- 足元: `Vec2`
- 走る向き: `Vec2`
- 体の大きさ: `Float`

### 爆発(Blast)

- 性質: 位置を持つ
- 届く長さ: `Float`
- 威力: `Nat`

### 続けて倒した勢い(Spree)

- 続けて倒した数: `Nat`
- 途切れるまで: `Pos`

### 戦い(Battle)

- 経過ステップ: `Nat`
- 主人公: `Hero`
- 名簿: `Array Nat`
- 体: `Crowd names (Body names)`
- 生え直し: `Array Sprout`
- 起きる爆発: `Array Blast`
- 地形: `Terrain`
- 見ている所: `Camera`
- 狙い: `Aiming`
- 投げた次に掴む押し方: `Option Pull`
- 群れ: `Tide`
- 倒した数: `Nat`
- 次の通し番号: `Nat`

### 勝ち負け(Verdict)

- 勝ち
- 負け

### 種類(Kind)

- 敵
- 物

### 出どころ(Origin)

- 地図の決まった所
- 壊れた物から
- 押し寄せる群れ

### 主人公(Hero)

- 性質: 位置を持つ、体力を持つ、押し飛ばされる
- 向き: `Vec2`
- レベル: `Level`
- 経験値: `Nat`
- 無敵の残り: `Option Pos`

### 体(Body)

- 歩いている
- 置いてある
- 持たれている
- 飛んでいる
- 壊れた

### 生え直しを待つ所(Sprout)

- 性質: 残り時間を持つ
- 生える所: `SeedId`

### いまの地形(Terrain)

- 升目: `TileMap cols rows Tile`

### 投げる狙い(Aiming)

- 向いている方
- カーソルの方

### 掴もうとした押し方(Pull)

- キーか指
- 指した場所

### 群れの様子(Tide)

- 静か
- 押し寄せる

### 敵(Species)

- スライム
- ゴブリン
- オーク
- ゴーレム
- ドラゴン

### 物(Thing)

- 小石
- 枝
- 岩
- 樽
- 木
- 大岩
- 小屋
- 塔
- 壁

### 初めに置く体(Seed)

- 種類: `Kind`
- 升: `Spot`
- 道をふさぐ: `Bool`

### 体力(Health)

- いまの体力: `Pos`
- 上限: `Pos`
- 条件: 上限を超えない: `now.val ≤ max.val`

### 歩いている(Prowling)

- 性質: 位置を持つ、体力を持つ、押し飛ばされる
- 種類: `Species`
- 考え: `Mind bodies`
- 出どころ: `Origin`

### 置いてある(Lying)

- 性質: 位置を持つ、体力を持つ
- 種類: `Thing`
- 出どころ: `Origin`

### 持たれている(Held)

- 性質: 体力を持つ
- 中身: `Cargo`
- 掴めた重さ: `Load`
- 離すと投げる操作: `Trigger`
- 出どころ: `Origin`

### 飛んでいる(Flying)

- 性質: 位置を持つ、体力を持つ、残り時間を持つ
- 種類: `Kind`
- 飛び方: `Flight`
- 勢い: `Vec2`
- 重さ: `Nat`
- 一緒に投げた技: `Option Combo`
- 当たった相手: `Array (Ref bodies)`
- 出どころ: `Origin`

### 壊れた(Broken)

- 跡: `Wreck`

### 升の地形(Tile)

- 草地
- 崖
- 掘った跡

### 敵の考え(Mind)

- うろつく
- 追う
- 石を蹴りに行く
- 構える
- 攻める
- 目を回す

### 手の中の物(Cargo)

- もがく敵
- 物

### 掴めた重さ(Load)

- 重さ: `Nat`
- 掴んだ時のレベル: `Level`
- 条件: 重さがレベル以下: `weight ≤ grip.val`

### 離すと投げる操作(Trigger)

- キーか指
- マウス

### 飛び方(Flight)

- 投げた
- 蹴られた
- 倒れて吹き飛んだ

### 二つを一緒に投げた時の技(Combo)

- ばくだん投げ
- ぐるぐる投げ
- はずみ投げ
- ブーメラン投げ
- はやて投げ
- ふたつ投げ

### うろつく(Idle)

- (中身なし)

### 追う(Chase)

- 次に攻めるまで: `Nat`

### 石を蹴りに行く(Fetch)

- 性質: 残り時間を持つ
- 狙う石: `Ref bodies`

### 構える(Windup)

- 性質: 残り時間を持つ
- 攻め方: `Blow`
- 向き: `Vec2`

### 攻める(Attack)

- 性質: 残り時間を持つ
- 攻め方: `Blow`
- 向き: `Vec2`

### 目を回す(Dazed)

- 性質: 残り時間を持つ

### 攻め方(Blow)

- 突進
- 足踏み
- 炎
