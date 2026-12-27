import Igata
namespace Game
open Igata

/-- 操作 -/
controls Key where
  /-- 左へ -/
  left := ArrowLeft, KeyA, StickLeft
  /-- 右へ -/
  right := ArrowRight, KeyD, StickRight
  /-- 上へ -/
  up := ArrowUp, KeyW, StickUp
  /-- 下へ -/
  down := ArrowDown, KeyS, StickDown
  /-- 決める -/
  decide := Enter, Space
  /-- 左の札 -/
  one := Digit1
  /-- 中の札 -/
  two := Digit2
  /-- 右の札 -/
  three := Digit3
  /-- どこでも押す -/
  click := Pointer
end Game
