import Igata
namespace Game
open Igata

/-- 調整値 -/
tuning Tuning where
  /-- 主人公の速さ -/
  heroSpeed : 0.5 .. 8 := 2.4
  /-- 敵の速さ -/
  foeSpeed : 0.2 .. 4 := 1.0
  /-- 30秒ごとの、敵の速さの伸び(%) -/
  hurrying : 0 .. 50 := 6
  /-- 敵の湧く間隔(ステップ) -/
  spawnEvery : 1 .. 120 := 30
  /-- 一度に湧く数 -/
  spawnCount : 1 .. 200 := 1
  /-- 湧く数が1増えるまで(ステップ) -/
  swarmEvery : 60 .. 7200 := 900
  /-- 敵の上限 -/
  maxFoes : 10 .. 10000 := 500
  /-- 10秒ごとの、敵の体力の伸び(%) -/
  toughening : 0 .. 100 := 17
  /-- 部品を運ぶ敵の来る間隔(ステップ) -/
  carrierEvery : 60 .. 7200 := 780
  /-- 木の実の落ちる間隔(ステップ) -/
  fruitEvery : 60 .. 7200 := 600
  /-- 弾を撃つ間隔(ステップ) -/
  fireEvery : 2 .. 90 := 28
  /-- 弾の速さ -/
  shotSpeed : 2 .. 20 := 9
  /-- 解放条件の重さ(%) -/
  needScale : 10 .. 400 := 100
  /-- 敵どうしの押し合い -/
  push : 0 .. 1 := 0.35
  /-- 画面の寄り -/
  zoom : 0.4 .. 2.5 := 1.0
end Game
