import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd, drag
  /-- 掴む、投げる -/
  grab : Press := space, keyZ, keyK, rightSide
  /-- 掴む、カーソルへ投げる -/
  click : Aim := leftButton
  /-- 配色を変える -/
  repaint : Press := keyC

/-- 手を出す先 -/
inductive Toward
  /-- 向いている方 -/
  | ahead
  /-- 指した所 -/
  | cursor (place : OnScreen)

def Action.toward (action : Action) : Option Toward :=
  match action.click with
  | some (.began place) => some (.cursor place)
  | _ => if action.grab then some .ahead else none
end Game
