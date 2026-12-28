import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 塗り合う長さ(秒) -/
  seconds : 10 .. 300 := 60
  /-- 歩く速さ -/
  walkSpeed : 1 .. 8 := 2.8
  /-- 相手の歩く速さの倍率 -/
  rivalPace : 0.2 .. 1.5 := 0.85
  /-- 相手の撃つ間(ステップ) -/
  rivalSprayEvery : 1 .. 60 := 7
  /-- 自分の色の上での速さの倍率 -/
  onOwn : 1 .. 3 := 1.35
  /-- 相手の色の上での速さの倍率 -/
  onOther : 0.1 .. 1 := 0.4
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
  /-- 1発で浴びるインク -/
  stainPerHit : 1 .. 100 := 10
  /-- 潜っている時に落ちるインク -/
  rinseSpeed : 1 .. 50 := 3
  /-- はじけて塗られる大きさ -/
  burstSize : 20 .. 250 := 95
  /-- 戻るまでの長さ(ステップ) -/
  awaySteps : 30 .. 600 := 180
  /-- 相手が狙ってくる割合 -/
  rivalAnger : 0 .. 1 := 0.45
  /-- 立っている時に戻るインク -/
  standingRefill : 0 .. 30 := 1
  /-- 潜っている時に戻るインク -/
  divingRefill : 1 .. 60 := 9
end Game
