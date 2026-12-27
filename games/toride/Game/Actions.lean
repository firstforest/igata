import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 見る所を動かす -/
  pan : Move := arrows, wasd
  /-- 選ぶ、囲む -/
  select : Aim := pointer
  /-- 命じる -/
  order : Aim := rightButton
  /-- 働き手を作る -/
  trainWorker : Press := digit1
  /-- 剣兵を作る -/
  trainSword : Press := digit2
  /-- 弓兵を作る -/
  trainBow : Press := digit3
  /-- 兵をすべて選ぶ -/
  everyone : Press := keyE
  /-- 進み方を変える -/
  manner : Press := keyF
  /-- 選ぶのをやめる -/
  letGo : Press := escape
end Game
