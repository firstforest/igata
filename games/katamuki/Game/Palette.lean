import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 背景 -/
  ground
  /-- 床 -/
  floor
  /-- 壁 -/
  wall
  /-- 壁の側面 -/
  wallSide
  /-- 青 -/
  blue
  /-- 赤 -/
  red
  /-- 岩 -/
  stone
  /-- 光 -/
  shine
  /-- 影と穴 -/
  shadow
  /-- 文字 -/
  paper
  /-- 目立つ文字 -/
  gold
  /-- 札 -/
  panel
  /-- 選択中の札 -/
  lit
  /-- 札の枠 -/
  edge

/-- 配色 -/
themes Theme where
  /-- 夜 -/
  night where
    ground := 0x171a2b
    floor := 0x2c3350
    wall := 0x505a85
    wallSide := 0x323957
    blue := 0x5ab8ff
    red := 0xff7a6b
    stone := 0xa9a294
    shine := 0xf4f1e8
    shadow := 0x0f1220
    paper := 0xf4f1e8
    gold := 0xffd166
    panel := 0x232842
    lit := 0x2f3760
    edge := 0x6f7aa8
  /-- 夕暮れ -/
  dusk where
    ground := 0x2b1a2e
    floor := 0x4a2b45
    wall := 0x8a4f6a
    wallSide := 0x5a3049
    blue := 0x6fd3e8
    red := 0xff8a4c
    stone := 0xb8a0a8
    shine := 0xfff1e0
    shadow := 0x180d1c
    paper := 0xffeedd
    gold := 0xffc857
    panel := 0x3a2340
    lit := 0x5e3a2e
    edge := 0xa56a8a
  /-- 砂浜 -/
  beach where
    ground := 0xf3e7cf
    floor := 0xe2cfa8
    wall := 0xb98d5e
    wallSide := 0x8d6541
    blue := 0x1f7fc4
    red := 0xd9482f
    stone := 0x8b8478
    shine := 0xfffaf0
    shadow := 0x4a3728
    paper := 0x3d2c20
    gold := 0xb3400e
    panel := 0xfbf3e0
    lit := 0xffdf9a
    edge := 0xc9a877
end Game
