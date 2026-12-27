import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd, drag
  /-- 左の札を選ぶ -/
  pickLeft : Press := digit1
  /-- 中の札を選ぶ -/
  pickMiddle : Press := digit2
  /-- 右の札を選ぶ -/
  pickRight : Press := digit3
end Game
