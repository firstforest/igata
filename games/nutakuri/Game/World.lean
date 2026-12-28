import Game.Effects
namespace Game
open Igata

/-- 世界 -/
structure World where
  /-- 乱数 -/
  rng : Rng
  /-- 場面 -/
  phase : Phase
  /-- 演出 -/
  effects : Effects
end Game
