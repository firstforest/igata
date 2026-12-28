import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd, drag
  /-- 出かける -/
  depart : Press := enter, space
  /-- 切り上げる -/
  leave : Press := escape
end Game
