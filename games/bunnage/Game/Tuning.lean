import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 主人公の速さ -/
  heroSpeed : 1 .. 8 := 2.7
  /-- 敵の速さ -/
  foeSpeed : 0.2 .. 3 := 1.0
  /-- 投げる速さ -/
  throwSpeed : 0.5 .. 2 := 1.0
  /-- 手の届く長さ -/
  arm : 5 .. 80 := 22
  /-- 投げる向きを寄せる角度 -/
  assist : 0 .. 60 := 20
  /-- 敵どうしの押し合い -/
  push : 0 .. 1 := 0.35
  /-- 押し寄せる敵の数 -/
  horde : 0 .. 1000 := 240
  /-- もらえる経験値 -/
  learning : 1 .. 50 := 1
  /-- 画面の寄り -/
  zoom : 0.4 .. 2 := 1.15
  /-- 着地の揺れ -/
  shake : 0 .. 3 := 1.0
end Game
