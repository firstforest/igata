import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : move := Arrows, WASD, Drag
  /-- 左の札を選ぶ -/
  pickLeft : press := Digit1
  /-- 中の札を選ぶ -/
  pickMiddle : press := Digit2
  /-- 右の札を選ぶ -/
  pickRight : press := Digit3
end Game
