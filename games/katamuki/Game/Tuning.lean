import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 1升転がる長さ(ステップ) -/
  pace : 1 .. 10 := 4
  /-- 終わりの画面までの間(ステップ) -/
  settleSteps : 1 .. 60 := 26
  /-- はらったと見なす長さ -/
  swipeLength : 10 .. 120 := 36
  /-- かたむく大きさ -/
  sway : 0 .. 20 := 7
  /-- 背景の色 -/
  ground : color := 0x171a2b
  /-- 床の色 -/
  floorColor : color := 0x2c3350
  /-- 壁の色 -/
  wallColor : color := 0x505a85
  /-- 青の色 -/
  blueColor : color := 0x5ab8ff
  /-- 赤の色 -/
  redColor : color := 0xff7a6b
end Game
