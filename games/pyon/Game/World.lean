import Game.Effects
namespace Game
open Igata

/-- 道のりの一番良い成績 -/
structure Best where
  /-- いちばん短いステップ -/
  steps : Nat
  /-- いちばん多いしずく -/
  drops : Nat
deriving Savable

def Best.both (a b : Best) : Best := { steps := min a.steps b.steps, drops := max a.drops b.drops }

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- 道のりごとの成績 -/
  records : Records Best
  /-- 演出 -/
  effects : Effects

saves World.records
end Game
