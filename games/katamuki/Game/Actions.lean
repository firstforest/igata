import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- かたむける -/
  tilt : Step := arrows, wasd, swipe
  /-- 一手もどす -/
  undo : Press := keyZ, backspace
  /-- やりなおす -/
  restart : Press := keyR
  /-- 面をえらぶ -/
  leave : Press := escape
  /-- 配色を変える -/
  repaint : Press := keyC
end Game
