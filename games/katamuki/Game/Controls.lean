import Igata
namespace Game
open Igata

/-- 操作 -/
controls Key where
  /-- 左へ -/
  left := ArrowLeft, KeyA, SwipeLeft
  /-- 右へ -/
  right := ArrowRight, KeyD, SwipeRight
  /-- 上へ -/
  up := ArrowUp, KeyW, SwipeUp
  /-- 下へ -/
  down := ArrowDown, KeyS, SwipeDown
  /-- 決める -/
  decide := Enter, Space
  /-- 一手もどす -/
  undo := KeyZ, Backspace
  /-- やりなおす -/
  restart := KeyR
  /-- 面をえらぶ -/
  leave := Escape, KeyQ
end Game
