import Game.Effects
import Game.Palette
namespace Game
open Igata

/-- 残す物 -/
structure Kept where
  /-- 面ごとの最少の手数 -/
  records : Records Pos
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
