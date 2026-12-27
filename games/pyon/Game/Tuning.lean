import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 走る速さ -/
  runSpeed : 1 .. 8 := 3.6
  /-- 走り出しと止まりの強さ -/
  grip : 0.05 .. 1 := 0.34
  /-- 空中での向きの変えやすさ -/
  airGrip : 0.05 .. 1 := 0.24
  /-- 跳ぶ強さ -/
  jumpSpeed : 6 .. 18 := 12.2
  /-- 重力 -/
  gravity : 0.2 .. 1.2 := 0.5
  /-- 離した時の重力の倍率 -/
  release : 1 .. 5 := 2.6
  /-- 落ちる速さの上限 -/
  fallLimit : 6 .. 24 := 12
  /-- 足を踏み外しても跳べる長さ(ステップ) -/
  graceSteps : 1 .. 20 := 6
  /-- 着地の前に押しても跳べる長さ(ステップ) -/
  wishSteps : 1 .. 20 := 7
  /-- きのこの強さ -/
  springSpeed : 8 .. 22 := 16
  /-- 虫を踏んではねる強さ -/
  stompSpeed : 4 .. 16 := 9
  /-- てんとう虫の速さ -/
  bugSpeed : 0.2 .. 4 := 1.1
  /-- バッタの跳ぶ強さ -/
  hopSpeed : 4 .. 14 := 9
  /-- 画面の寄り -/
  zoom : 0.6 .. 2 := 1.2
  /-- 画面が追いつく速さ -/
  follow : 0.02 .. 1 := 0.09
  /-- 空の色 -/
  skyColor : color := 0xbfe3e0
  /-- 土の色 -/
  soilColor : color := 0x7a5a44
  /-- 草の色 -/
  grassColor : color := 0x6fae4f
  /-- カエルの色 -/
  frogColor : color := 0x3fa35b
end Game
