import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 走る -/
  run : Across := arrows, wasd, drag
  /-- 跳ぶ -/
  jump : Hold := space, arrowUp, keyW, keyZ, keyK, rightSide
  /-- 道のりをえらぶ -/
  leave : Press := escape
end Game
