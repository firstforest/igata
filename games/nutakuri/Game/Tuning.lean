import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 歩く速さ -/
  walkSpeed : 1 .. 8 := 2.8
  /-- 自分の色の上での速さの倍率 -/
  onMine : 1 .. 3 := 1.35
  /-- 相手の色の上での速さの倍率 -/
  onTheirs : 0.1 .. 1 := 0.4
  /-- 潜っている時の速さの倍率 -/
  diving : 1 .. 4 := 2.3
  /-- 撃つ間(ステップ) -/
  sprayEvery : 1 .. 30 := 4
  /-- 1発で使うインク -/
  sprayCost : 1 .. 100 := 12
  /-- 飛ぶ距離 -/
  reach : 60 .. 500 := 230
  /-- 飛ぶ速さ -/
  dropSpeed : 3 .. 20 := 9
  /-- 散らばり -/
  scatter : 0 .. 1 := 0.13
  /-- 落ちた所に広がる大きさ -/
  splatSize : 8 .. 80 := 25
  /-- 立っている時に戻るインク -/
  standingRefill : 0 .. 30 := 1
  /-- 潜っている時に戻るインク -/
  divingRefill : 1 .. 60 := 9
end Game
