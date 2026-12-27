import Game.Stage
namespace Game
open Igata

/-- 当てる -/
stage strike (scene : Scene names) : Blows names

/-- 矢が当たる -/
system arrows in strike reads landed := do
  for w in landed do wound w

/-- 剣で斬る -/
system swords in strike reads swings := do
  for w in swings do wound w

assemble strike
end Game
