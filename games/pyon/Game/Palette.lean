import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 空 -/
  sky
  /-- 遠い丘 -/
  farHill
  /-- 近い丘 -/
  nearHill
  /-- 土 -/
  soil
  /-- 枝と土の影 -/
  bark
  /-- 草 -/
  grass
  /-- 葉 -/
  leaf
  /-- 花 -/
  petal
  /-- つぼみ -/
  bud
  /-- 花の芯 -/
  pollen
  /-- 水 -/
  water
  /-- とげ -/
  thorn
  /-- 奥のとげ -/
  deepThorn
  /-- きのこ -/
  mushroom
  /-- カエル -/
  frogSkin
  /-- カエルの足 -/
  frogShade
  /-- カエルの腹 -/
  belly
  /-- てんとう虫 -/
  ladybug
  /-- バッタ -/
  hopper
  /-- バッタの足 -/
  hopperLeg
  /-- 濃い文字と線 -/
  ink
  /-- 明るい文字と札 -/
  paper

/-- 配色 -/
themes Theme where
  /-- 昼 -/
  day where
    sky := 0xbfe3e0
    farHill := 0x9fccc0
    nearHill := 0x82b8a3
    soil := 0x7a5a44
    bark := 0x68523f
    grass := 0x6fae4f
    leaf := 0x2f7d4f
    petal := 0xf07ca3
    bud := 0xac7c85
    pollen := 0xffd166
    water := 0x3d9ad1
    thorn := 0x8a3b5c
    deepThorn := 0x6d2f4a
    mushroom := 0xe4572e
    frogSkin := 0x3fa35b
    frogShade := 0x378750
    belly := 0xd9efb5
    ladybug := 0xd7362f
    hopper := 0xa3c437
    hopperLeg := 0x7c9a1f
    ink := 0x21332f
    paper := 0xfaf6e9
end Game
