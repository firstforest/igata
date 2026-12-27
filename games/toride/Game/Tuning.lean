import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 駒の速さ -/
  pace : 0.3 .. 4 := 1.0
  /-- 駒どうしの押し合い -/
  push : 0 .. 1 := 0.35
  /-- 見る所を動かす速さ -/
  panSpeed : 2 .. 30 := 11
  /-- 画面の寄り -/
  zoom : 0.7 .. 2 := 1.0
  /-- 掘る長さ(ステップ) -/
  digSteps : 10 .. 400 := 120
  /-- 一度に運ぶ量 -/
  loadOf : 1 .. 50 := 8
  /-- 相手が一度に運ぶ量 -/
  rivalLoad : 1 .. 50 := 7
  /-- 相手が最初に攻める人数 -/
  firstWave : 1 .. 40 := 5
  /-- 作る速さ -/
  haste : 1 .. 60 := 1
  /-- 1つの軍の上限 -/
  mostUnits : 10 .. 5000 := 60
  /-- 始めの剣兵 -/
  firstSwords : 0 .. 5000 := 2
  /-- 地面の色 -/
  ground : color := 0x2c3e33
  /-- 自分の色 -/
  mineColor : color := 0x5bb8ff
  /-- 相手の色 -/
  theirsColor : color := 0xff7a6b
end Game
