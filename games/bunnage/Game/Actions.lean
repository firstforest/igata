import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd, drag
  /-- 掴む、投げる -/
  grab : Press := space, keyZ, keyK, rightSide
end Game
