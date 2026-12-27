import Igata
namespace Game
open Igata

/-- 色の役割 -/
palette where
  /-- 地面 -/
  ground
  /-- 岩の影 -/
  rockShadow
  /-- 岩と枠 -/
  stone
  /-- 岩の側面 -/
  stoneSide
  /-- 小さな地図の地面 -/
  mapGround
  /-- 影 -/
  ink
  /-- 文字と光 -/
  paper
  /-- 鉱石と目立つ文字 -/
  gold
  /-- 草と行き先と体力 -/
  leaf
  /-- 自分 -/
  mineColor
  /-- 自分の弾と倒れる兵 -/
  minePale
  /-- 相手 -/
  theirsColor
  /-- 相手の弾と倒れる兵 -/
  theirsPale
  /-- 下の板 -/
  panel
  /-- 札 -/
  raisedPanel

/-- 配色 -/
themes Theme where
  /-- 草原 -/
  plain where
    ground := 0x2c3e33
    rockShadow := 0x1d2825
    stone := 0x6f7b80
    stoneSide := 0x4e585c
    mapGround := 0x26362e
    ink := 0x10161a
    paper := 0xf4f1e8
    gold := 0xffd166
    leaf := 0x8fe388
    mineColor := 0x5bb8ff
    minePale := 0xb7daf1
    theirsColor := 0xff7a6b
    theirsPale := 0xf8c1b6
    panel := 0x1c262c
    raisedPanel := 0x2b3940
end Game
