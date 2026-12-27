import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 走る -/
  run : Move := arrows, wasd, drag
  /-- 跳ぶ -/
  jump : Hold := space, keyZ, keyK, rightSide
  /-- 道のりをえらぶ -/
  leave : Press := escape
end Game
