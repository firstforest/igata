import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 床 -/
  bareFloor
  /-- 壁 -/
  wallTop
  /-- 壁の側面 -/
  wallSide
  /-- 上の帯と輪郭 -/
  ink
  /-- 文字と光 -/
  paper
  /-- 目立つ文字 -/
  accent
  /-- 自分のインク -/
  mineInk
  /-- 自分のインクの厚み -/
  mineDeep
  /-- 自分のインクの照り -/
  mineShine
  /-- 相手のインク -/
  theirsInk
  /-- 相手のインクの厚み -/
  theirsDeep
  /-- 相手のインクの照り -/
  theirsShine

/-- 配色 -/
themes Theme where
  /-- Sweetie 16 -/
  sweetie16 where
    bareFloor := 0xf4f4f4
    wallTop := 0x566c86
    wallSide := 0x333c57
    ink := 0x1a1c2c
    paper := 0xf4f4f4
    accent := 0xffcd75
    mineInk := 0x41a6f6
    mineDeep := 0x3b5dc9
    mineShine := 0x73eff7
    theirsInk := 0xef7d57
    theirsDeep := 0xb13e53
    theirsShine := 0xffcd75
end Game
