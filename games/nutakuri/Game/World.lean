import Game.Effects
namespace Game
open Igata

/-- 世界 -/
structure World where
  /-- 乱数 -/
  rng : Rng
  /-- 塗り合い -/
  round : Round
  /-- 演出 -/
  effects : Effects
end Game
