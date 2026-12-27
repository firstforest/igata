import Game.Effects
namespace Game
open Igata

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- 面ごとの最少の手数 -/
  records : Records Pos
  /-- 演出 -/
  effects : Effects

saves World.records
end Game
