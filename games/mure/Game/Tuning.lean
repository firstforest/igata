import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 主人公の速さ -/
  heroSpeed : 0.5 .. 8 := 2.4
  /-- 敵の速さ -/
  foeSpeed : 0.2 .. 4 := 1.0
  /-- 敵の湧く間隔(ステップ) -/
  spawnEvery : 1 .. 120 := 24
  /-- 一度に湧く数 -/
  spawnCount : 1 .. 200 := 2
  /-- 敵の上限 -/
  maxFoes : 10 .. 10000 := 600
  /-- 弾を撃つ間隔(ステップ) -/
  fireEvery : 2 .. 90 := 34
  /-- 弾の速さ -/
  shotSpeed : 2 .. 20 := 8
  /-- 敵どうしの押し合い -/
  push : 0 .. 1 := 0.35
  /-- 画面の寄り -/
  zoom : 0.4 .. 2.5 := 1.0
  /-- カードの登場の長さ(ステップ) -/
  cardSteps : 1 .. 60 := 14
  /-- 地面の色 -/
  ground : color := 0x141c2f
  /-- 主人公の色 -/
  heroColor : color := 0x5eead4
  /-- 敵の色 -/
  foeColor : color := 0xb5446e
end Game
