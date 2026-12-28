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
  /-- 狙う -/
  mouse : Hover := mouse
  /-- 配色を変える -/
  repaint : Press := keyC

def Action.clicked (action : Action) : Option OnScreen := match action.click with | some (.began place) => some place | _ => none
def Action.pressed (action : Action) : Option OnScreen := action.click.map fun | .began place | .going place => place
def Action.reaches (action : Action) : Bool := (action.grab matches some .began) || action.clicked.isSome
def Action.grips (action : Action) : Bool := action.grab.isSome || action.click.isSome

/-- 投げる狙い -/
inductive Aiming
  /-- 向いている方 -/
  | ahead (mouse : Option OnScreen)
  /-- カーソルの方 -/
  | cursor (place : OnScreen)

namespace Aiming
def mouse : Aiming → Option OnScreen | .ahead mouse => mouse | .cursor place => some place
def follow (was : Aiming) (action : Action) : Aiming :=
  match action.pressed, action.mouse, was with
  | some place, _, _ => .cursor place
  | none, none, _ => .ahead none
  | none, some place, .cursor _ => .cursor place
  | none, some place, .ahead none => .ahead (some place)
  | none, some place, .ahead (some rest) => if Vec2.dist place.vec rest.vec > 4 then .cursor place else .ahead (some rest)
def byKey (a : Aiming) : Aiming := .ahead a.mouse
end Aiming
end Game
