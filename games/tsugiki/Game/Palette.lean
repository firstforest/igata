import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 地面 -/
  ground
  /-- 地面の草 -/
  grass
  /-- 影と目 -/
  ink
  /-- 文字と光 -/
  paper
  /-- 薄い文字 -/
  mist
  /-- 札 -/
  panel
  /-- 札のふち -/
  rim
  /-- 選んだ札 -/
  lit
  /-- 枝 -/
  bark
  /-- 咲いた花と目立つ文字 -/
  bloomed
  /-- 写しの流れ -/
  echo
  /-- 促しの流れ -/
  quick
  /-- 芽と主人公 -/
  leaf
  /-- 経験値 -/
  dew
  /-- 討伐 -/
  blood
  /-- 無傷 -/
  shell
  /-- 木の実 -/
  fruitRed
  /-- 静止 -/
  calm
  /-- 弾と刃 -/
  steel
  /-- 雷と波 -/
  spark
  /-- 爆発 -/
  ember
  /-- ふつうの敵 -/
  berry
  /-- すばやい敵 -/
  amber
  /-- 大きい敵 -/
  crimson

/-- 配色 -/
themes Theme where
  /-- 夜の庭 -/
  endesga32 where
    ground := 0x193c3e
    grass := 0x265c42
    ink := 0x181425
    paper := 0xffffff
    mist := 0x8b9bb4
    panel := 0x262b44
    rim := 0x5a6988
    lit := 0x3a4466
    bark := 0xb86f50
    bloomed := 0xfee761
    echo := 0x0099db
    quick := 0xf6757a
    leaf := 0x63c74d
    dew := 0x2ce8f5
    blood := 0xe43b44
    shell := 0xc0cbdc
    fruitRed := 0xf77622
    calm := 0xb55088
    steel := 0xead4aa
    spark := 0x2ce8f5
    ember := 0xfeae34
    berry := 0xb55088
    amber := 0xf77622
    crimson := 0xa22633
end Game
