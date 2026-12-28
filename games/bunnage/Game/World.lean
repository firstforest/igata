import Game.Effects
import Game.Palette
namespace Game
open Igata

/-- いちばん良い成績 -/
structure Best where
  /-- 倒すまでの短いステップ -/
  steps : Nat
deriving Savable

def Best.both (a b : Best) : Best := { steps := min a.steps b.steps }

/-- 残す物 -/
structure Kept where
  /-- 成績 -/
  records : Records Best
  /-- 配色 -/
  theme : Theme
deriving Savable

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- 残す物 -/
  kept : Kept
  /-- 演出 -/
  effects : Effects

saves World.kept
end Game
