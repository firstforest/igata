import Igata
namespace Game
open Igata

abbrev topLevel : Nat := 5
/-- レベル -/
abbrev Level := { n : Nat // 1 ≤ n ∧ n ≤ topLevel }

namespace Level
def first : Level := ⟨1, by decide⟩
def all : List Level := (List.finRange topLevel).map fun i => ⟨i.val + 1, by omega⟩
def next? (l : Level) : Option Level := if h : l.val < topLevel then some ⟨l.val + 1, by omega⟩ else none
def toNext (l : Level) : Nat := match l.val with | 1 => 150 | 2 => 900 | 3 => 2800 | _ => 6000
def radius (l : Level) : Float := match l.val with | 1 => 13 | 2 => 16 | 3 => 20 | 4 => 25 | _ => 31
def outskirts (l : Level) : Float := 500 + 40 * l.val.fastFloat
def throngShare (l : Level) : Nat := match l.val with | 1 => 17 | 2 => 40 | 3 => 65 | 4 => 85 | _ => 100
def health (l : Level) : Pos := match l.val with | 1 => 20 | 2 => 26 | 3 => 34 | 4 => 44 | _ => 56
end Level

/-- 敵 -/
inductive Species
  /-- スライム -/
  | slime
  /-- ゴブリン -/
  | goblin
  /-- オーク -/
  | orc
  /-- ゴーレム -/
  | golem
  /-- ドラゴン -/
  | dragon
deriving DecidableEq

/-- 物 -/
inductive Thing
  /-- 小石 -/
  | pebble
  /-- 枝 -/
  | branch
  /-- 岩 -/
  | rock
  /-- 樽 -/
  | barrel
  /-- 木 -/
  | tree
  /-- 大岩 -/
  | boulder
  /-- 小屋 -/
  | hut
  /-- 塔 -/
  | tower
  /-- 壁 -/
  | wall
deriving DecidableEq

/-- 種類 -/
inductive Kind
  /-- 敵 -/
  | foe (species : Species)
  /-- 物 -/
  | thing (thing : Thing)
deriving DecidableEq

/-- 飛ぶ道すじ -/
inductive Route
  /-- まっすぐ -/
  | straight
  /-- 落ちてから転がる -/
  | rolls
  /-- 投げた人へ戻る -/
  | returns
  /-- 当たるたびに次へ弾む -/
  | bounces
  /-- 投げた人のまわりを回る -/
  | circles

namespace Species
def route : Species → Route | .slime => .bounces | .goblin | .orc | .golem | .dragon => .straight
def weight : Species → Nat | .slime => 1 | .goblin => 2 | .orc => 3 | .golem => 4 | .dragon => 6
def health : Species → Pos | .slime => 6 | .goblin => 14 | .orc => 30 | .golem => 60 | .dragon => 960
def worth : Species → Nat | .slime => 1 | .goblin => 3 | .orc => 8 | .golem => 20 | .dragon => 0
def patience : Species → Nat | .slime => 240 | .goblin => 180 | .orc => 150 | .golem => 120 | .dragon => 72
def radius : Species → Float | .slime => 13 | .goblin => 14 | .orc => 20 | .golem => 28 | .dragon => 42
def stompReach (s : Species) : Float := s.radius + 70
def flies (s : Species) : Bool := s = .dragon
def pace : Species → Float | .slime => 1 | .goblin => 1.9 | .orc => 1.3 | .golem => 0.8 | .dragon => 1.2
def bite : Species → Nat | .slime => 1 | .goblin => 1 | .orc => 2 | .golem => 2 | .dragon => 3
def sight : Species → Float | .slime => 230 | .goblin => 290 | .orc => 300 | .golem => 300 | .dragon => 430
def regrowth : Species → Option Pos | .slime => some 900 | .goblin => some 1500 | .orc => some 2100 | .golem => some 2700 | .dragon => none
end Species

namespace Thing
def route : Thing → Route | .branch => .returns | .rock | .boulder => .rolls | .pebble | .barrel | .tree | .hut | .tower | .wall => .straight
def weight : Thing → Nat | .pebble | .branch => 1 | .rock | .barrel => 2 | .tree => 3 | .boulder | .hut => 4 | .tower | .wall => 5
def toughness : Thing → Pos | .barrel => 1 | .pebble => 4 | .branch => 6 | .rock => 10 | .hut => 14 | .wall => 16 | .tree => 20 | .tower => 30 | .boulder => 30
def landingWear : Thing → Nat | .hut => 14 | .tower => 15 | t => t.weight
def radius : Thing → Float | .pebble => 8 | .branch => 10 | .rock => 18 | .barrel => 16 | .tree => 18 | .boulder => 24 | .hut => 34 | .tower => 27 | .wall => 30
def tall : Thing → Float | .tree => 54 | .tower => 76 | .hut => 58 | t => t.radius
def regrowth : Thing → Option Pos | .pebble | .branch => some 480 | .rock => some 900 | .barrel => some 1200 | .tree => some 1800 | .boulder => some 1500 | .tower => some 2100 | .hut | .wall => none
def blocks : Thing → Bool | .pebble | .branch => false | _ => true
end Thing

namespace Kind
def route : Kind → Route | .foe s => s.route | .thing t => t.route
def weight : Kind → Nat | .foe s => s.weight | .thing t => t.weight
def health : Kind → Pos | .foe s => s.health | .thing t => t.toughness
def radius : Kind → Float | .foe s => s.radius | .thing t => t.radius
def tall : Kind → Float | .foe s => s.radius | .thing t => t.tall
def regrowth : Kind → Option Pos | .foe s => s.regrowth | .thing t => t.regrowth
def blocks : Kind → Bool | .foe _ => false | .thing t => t.blocks
end Kind

/-- 二つを一緒に投げた時の技 -/
inductive Combo
  /-- ばくだん投げ -/
  | bomb
  /-- ぐるぐる投げ -/
  | whirl (lastAngle : Float)
  /-- はずみ投げ -/
  | bounce
  /-- ブーメラン投げ -/
  | boomerang
  /-- はやて投げ -/
  | swift
  /-- ふたつ投げ -/
  | twin

namespace Combo
def of (a b : Kind) (lastAngle : Float) : Combo :=
  let either (k : Kind) : Bool := a = k || b = k
  let heavy := max a.weight b.weight ≥ 3
  if either (.thing .barrel) then .bomb
  else if either (.thing .branch) then if heavy then .boomerang else .whirl lastAngle
  else if either (.foe .slime) then .bounce
  else if either (.thing .pebble) && heavy then .swift
  else .twin
def called : Combo → String | .bomb => "ばくだん投げ" | .whirl _ => "ぐるぐる投げ" | .bounce => "はずみ投げ" | .boomerang => "ブーメラン投げ" | .swift => "はやて投げ" | .twin => "ふたつ投げ"
def route (own : Route) : Combo → Route | .whirl _ => .circles | .bounce => .bounces | .boomerang => .returns | .bomb | .swift | .twin => own
def pull (a b : Nat) : Combo → Nat | .boomerang | .swift => min a b | .bomb | .whirl _ | .bounce | .twin => max a b
end Combo
end Game
