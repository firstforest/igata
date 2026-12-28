import Igata
import Game.Tuning
import Game.Enemy
import Game.Hero
namespace Game
open Igata

variable [Tuning]

/-- 弾 -/
structure Shot (names : Array Nat) has Located, Timed where
  /-- 向き -/
  dir : Vec2
  /-- 当たった時の威力 -/
  power : Nat
  /-- あと何体に当たるか -/
  bite : Pos
  /-- もう当たった敵 -/
  struck : Array (Ref names)

/-- 経験値の石 -/
structure Gem has Located where
  /-- 経験値 -/
  worth : Pos

/-- 木の実 -/
structure Fruit has Located

/-- 落ちている部品 -/
structure Loot has Located where
  /-- 部品 -/
  part : Part

/-- 誘爆 -/
structure Blast has Located where
  /-- 届く先 -/
  reach : Float
  /-- 威力 -/
  power : Nat

/-- 場の物 -/
structure Props (names : Array Nat) where
  /-- 弾 -/
  shots : Array (Shot names) := #[]
  /-- 経験値の石 -/
  gems : Array Gem := #[]
  /-- 木の実 -/
  fruits : Array Fruit := #[]
  /-- 落ちている部品 -/
  loots : Array Loot := #[]
  /-- 次に起こる爆発 -/
  blasts : Array Blast := #[]

/-- 戦い -/
structure Battle where
  /-- 経過ステップ -/
  clock : Nat
  /-- 主人公 -/
  hero : Hero
  /-- ランの中の木 -/
  canopy : Canopy
  /-- 名簿 -/
  names : Array Nat
  /-- 生きている敵 -/
  foes : Crowd names Enemy.Alive
  /-- 場の物 -/
  props : Props names
  /-- 次の通し番号 -/
  nextName : Nat
  /-- 次に撃つまで -/
  cooldown : Nat
  /-- 倒した数 -/
  kills : Nat
  /-- 拾った部品 -/
  found : Array Part

def Battle.fresh (tree : Tree) : Battle :=
  { clock := 0, hero := .fresh, canopy := .sprout tree, names := #[], foes := .empty, props := {}, nextName := 1, cooldown := 30, kills := 0, found := #[] }

/-- 1ステップ戦った結果 -/
inductive Outcome
  | ongoing (battle : Battle)
  | dead (battle : Battle)

def Outcome.battle : Outcome → Battle | .ongoing b => b | .dead b => b

/-- 手 -/
inductive Hand
  /-- 空いている -/
  | empty
  /-- 部品を持っている -/
  | holding (part : Part)
  /-- 木の部品を見ている -/
  | regarding (spot : Spot)
deriving DecidableEq

/-- 場面 -/
machine Phase where
  /-- 木を継ぐ -/
  state Tending where
    /-- 手 -/
    hand : Hand
    /-- 手持ちのページ -/
    page : Nat
  /-- 戦闘中 -/
  state Running where
    /-- 戦い -/
    battle : Battle
  /-- ランの終わり -/
  state Over where
    /-- 最後の様子 -/
    battle : Battle
  /-- 起動 -/
  entry wake : Tending := { hand := .empty, page := 0 }
  /-- 手を変える -/
  transition reach (t : Tending) (hand : Hand) : Tending := { t with hand }
  /-- ページをめくる -/
  transition turnPage (t : Tending) (page : Nat) : Tending := { t with page }
  /-- 出かける -/
  transition depart (_t : Tending) (tree : Tree) : Running := { battle := .fresh tree }
  transition advance (_r : Running) (o : Outcome) : /-- 戦い続ける -/ Running | /-- 力尽きる -/ Over :=
    match o with
    | .ongoing battle => .running { battle }
    | .dead battle => .over { battle }
  /-- 切り上げる -/
  transition quit (r : Running) : Over := { battle := r.battle }
  /-- 庭へ帰る -/
  transition goHome (_o : Over) : Tending := { hand := .empty, page := 0 }

def Phase.battle? : Phase → Option Battle
  | .tending _ => none
  | .running r => some r.battle
  | .over o => some o.battle

/-- 当たった所 -/
structure Blow where
  foe : Nat
  pos : Vec2
  power : Nat

/-- 起きたこと -/
inductive Cue
  | depart | shoot | gem | fruit | hurt | dead | plant | uproot
  | hit (blows : Array Blow)
  | kill (fallen : Array Enemy.Fallen)
  | thunder (path : Array Vec2)
  | wave (center : Vec2) (reach : Float)
  | blast (blasts : Array Blast)
  | bloom (blooms : Array Bloom)
  | loot (parts : Array Part)
end Game
