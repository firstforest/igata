import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- かたむける -/
  tilt : step := Arrows, WASD, Swipe
  /-- 一手もどす -/
  undo : press := KeyZ, Backspace
  /-- やりなおす -/
  restart : press := KeyR
  /-- 面をえらぶ -/
  leave : press := Escape
end Game
