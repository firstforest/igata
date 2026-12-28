import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd, drag
  /-- 掴んでいる、離して投げる -/
  grab : Hold := space, keyZ, keyK, rightSide
  /-- 掴んでいる、離してカーソルへ投げる -/
  click : Aim := leftButton
  /-- 二つ目を掴む -/
  pair : Press := keyX, keyJ
  /-- 指した二つ目を掴む -/
  pairAt : Aim := rightButton
  /-- 狙う -/
  mouse : Hover := mouse
  /-- 配色を変える -/
  repaint : Press := keyC

/-- 離すと投げる操作 -/
inductive Trigger
  /-- キーか指 -/
  | button
  /-- マウス -/
  | mouse
deriving DecidableEq

/-- 掴もうとした押し方 -/
inductive Pull
  /-- キーか指 -/
  | button
  /-- 指した場所 -/
  | mouse (spot : Vec2)

def Pull.trigger : Pull → Trigger | .button => .button | .mouse _ => .mouse

namespace Action
def clicked (action : Action) : Option OnScreen := match action.click with | some (.began place) => some place | _ => none
def pulled (action : Action) (camera : Camera) : Option Pull :=
  action.clicked.map (fun place => .mouse (camera.toWorld place)) <|> if action.grab matches some .began then some .button else none
def keeps (action : Action) : Trigger → Bool | .button => action.grab.isSome | .mouse => action.click.isSome
def pointed (action : Action) (holding : Option Trigger) : Option OnScreen :=
  if holding = some .mouse then action.click.map fun | .began place | .going place => place else action.clicked
end Action

/-- 二つ目の選び方 -/
inductive Second
  /-- 近い物 -/
  | nearest
  /-- 指した物 -/
  | at (spot : Vec2)

def Action.second (action : Action) (camera : Camera) : Option Second :=
  match action.pairAt with
  | some (.began place) => some (.at (camera.toWorld place))
  | some (.going _) | none => if action.pair then some .nearest else none

/-- 投げる狙い -/
inductive Aiming
  /-- 向いている方 -/
  | ahead (mouse : Option OnScreen)
  /-- カーソルの方 -/
  | cursor (place : OnScreen)

namespace Aiming
def mouse : Aiming → Option OnScreen | .ahead mouse => mouse | .cursor place => some place
def follow (was : Aiming) (action : Action) (holding : Option Trigger) : Aiming :=
  match action.pointed holding, action.mouse, was with
  | some place, _, _ => .cursor place
  | none, none, _ => if holding = some .mouse then was else .ahead none
  | none, some place, .cursor _ => .cursor place
  | none, some place, .ahead none => .ahead (some place)
  | none, some place, .ahead (some rest) => if Vec2.dist place.vec rest.vec > 4 then .cursor place else .ahead (some rest)
def byKey (a : Aiming) : Aiming := .ahead a.mouse
end Aiming
end Game
