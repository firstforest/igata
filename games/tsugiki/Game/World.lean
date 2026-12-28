import Game.Effects
namespace Game
open Igata

/-- 一番良い成績 -/
structure Best where
  /-- いちばん長いステップ -/
  steps : Nat
  /-- いちばん多く倒した数 -/
  kills : Nat
deriving Savable

/-- 残す物 -/
structure Kept where
  /-- 庭 -/
  garden : Garden
  /-- 一番良い成績 -/
  best : Best
deriving Savable

def Kept.fresh : Kept := { garden := .fresh, best := { steps := 0, kills := 0 } }
def Kept.record (k : Kept) (b : Battle) : Kept :=
  { k with best := { steps := max k.best.steps b.clock, kills := max k.best.kills b.kills } }

/-- 世界 -/
structure World where
  /-- 乱数 -/
  rng : Rng
  /-- 場面 -/
  phase : Phase
  /-- 残す物 -/
  kept : Kept
  /-- 演出 -/
  effects : Effects

saves World.kept
end Game
