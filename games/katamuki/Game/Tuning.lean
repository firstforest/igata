import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 1升転がる長さ(ステップ) -/
  pace : 1 .. 10 := 4
  /-- 終わりの画面までの間(ステップ) -/
  settleSteps : 1 .. 60 := 26
  /-- かたむく大きさ -/
  sway : 0 .. 20 := 7
end Game
