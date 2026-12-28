import Game.Stage
import Game.Actions
import Game.Tuning
namespace Game
open Igata

variable [Tuning]

def halfWidth : Float := 11

def Canvas.hasRoom (c : @& Canvas) (p : Vec2) : Bool :=
  [(-halfWidth, -halfWidth), (halfWidth, -halfWidth), (-halfWidth, halfWidth), (halfWidth, halfWidth)].all fun (dx, dy) => c.at (p + ⟨dx, dy⟩) != .wall

def Canvas.slide (c : @& Canvas) (start goal : Vec2) : Vec2 :=
  if c.hasRoom goal then goal
  else if c.hasRoom ⟨goal.x, start.y⟩ then ⟨goal.x, start.y⟩
  else if c.hasRoom ⟨start.x, goal.y⟩ then ⟨start.x, goal.y⟩
  else start

def Cell.paceStanding : Cell → Float
  | .wall | .floor none => 1
  | .floor (some .mine) => onMine.val
  | .floor (some .theirs) => onTheirs.val

def Action.heading (a : Action) (camera : Camera) (p : Painter) : Vec2 :=
  match a.pointed with
  | some place => let to := camera.toWorld place - p.pos; if to.len > 1 then to.unit else p.facing
  | none => if a.walk.len2 > 0 then a.walk else p.facing

def Painter.Standing.tryDive (s : Painter.Standing) (canvas : Canvas) : Painter :=
  if onMine : canvas.at s.pos = .floor (some .mine) then .submerged (s.sink canvas onMine) else .standing s

/-- 動く -/
stage walk (action : Action) (r : @& Round) : Walked :=
  let canvas := r.canvas
  let dir := action.heading r.camera r.painter
  let going (start : Vec2) (pace : Float) : Vec2 := canvas.slide start (start + action.walk * (walkSpeed.val * pace))
  match r.painter with
  | .standing s =>
    let s := (s.ready.face dir).refill standingRefill.nat
    let s := s.moveTo (going s.pos (canvas.at s.pos).paceStanding)
    if action.dive.isNone then { painter := .standing s, crossing := #[] }
    else match s.tryDive canvas with
      | .submerged s => { painter := .submerged s, crossing := #[.sink] }
      | .standing s => { painter := .standing s, crossing := #[] }
  | .submerged s =>
    let wasFull := s.tank = .full
    let s := (s.face dir).refill divingRefill.nat
    let s := s.moveTo (going s.pos diving.val)
    let filled : Array Cue := if s.tank = .full ∧ ¬ wasFull then #[.filled] else #[]
    if action.dive.isSome && canvas.at s.pos = .floor (some .mine) then
      { painter := .submerged s, crossing := filled ++ if action.walk.len2 > 0 && r.clock % 4 = 0 then #[.ripple s.pos] else #[] }
    else { painter := .standing s.surface, crossing := filled.push .surface }
end Game
