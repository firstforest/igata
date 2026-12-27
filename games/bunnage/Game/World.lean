import Game.Effects
namespace Game
open Igata

/-- いちばん良い成績 -/
structure Best where
  /-- 倒すまでの短いステップ -/
  steps : Nat
deriving Savable

def Best.both (a b : Best) : Best := { steps := min a.steps b.steps }

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- 成績 -/
  records : Records Best
  /-- 演出 -/
  effects : Effects

saves World.records
end Game
