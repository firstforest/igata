import Game.Stage
import Game.Actions
import Game.Tuning
namespace Game
open Igata

variable [Tuning]

def halfWidth : Float := 11

def Canvas.hasRoom (c : @& Canvas) (p : Vec2) : Bool :=
  [(-halfWidth, -halfWidth), (halfWidth, -halfWidth), (-halfWidth, halfWidth), (halfWidth, halfWidth)].all fun (dx, dy) => c.at (p + ⟨dx, dy⟩) != .wall

def Canvas.clearBetween (c : @& Canvas) (a b : Vec2) : Bool :=
  let n := (Vec2.dist a b / 10).toUInt32.toNat + 1
  (List.range (n + 1)).all fun k => c.hasRoom (Vec2.mix a b (k.fastFloat / n.fastFloat))

def Trigger.follow (t : Trigger) (spray : Option Aimed) : Trigger :=
  match t, spray with
  | .released r, some (.began _) => .pulled r.pull
  | .pulled p, none => .released p.release
  | t, _ => t

def Action.order (a : Action) (trigger : Trigger) (camera : Camera) : Order :=
  { walk := a.walk, look := a.pointed.map camera.toWorld, dive := a.dive.isSome
    spray := match trigger with
      | .pulled _ => a.spray.map fun aimed => camera.toWorld (Aimed.place aimed)
      | .released _ => none }

def rivalCoat : Cell := .floor (some .theirs)

def Canvas.worth (c : @& Canvas) (p : Vec2) : Float :=
  [(-40.0, 0.0), (40.0, 0.0), (0.0, -40.0), (0.0, 40.0), (0.0, 0.0)].foldl (init := 0) fun sum (dx, dy) =>
    sum + match c.at (p + ⟨dx, dy⟩) with
      | .floor (some .mine) => 1.3
      | .floor none => 1
      | .floor (some .theirs) | .wall => 0

def tankLow : Float := 0.2
def tankEnough : Float := 0.9

def stainHeavy : Float := 0.5
def Body.weary (b : Body) : Bool := b.tank.share < tankLow || b.stain.share > stainHeavy
def Body.rested (b : Body) : Bool := b.tank.share > tankEnough && b.stain = .clean

def Round.pickGoal (r : @& Round) (me : Body) : Rand (Option Vec2) := do
  let size := r.canvas.area.size
  let mut best : Option (Vec2 × Float) := none
  for _ in [0:12] do
    let goal : Vec2 := ⟨← Rand.range 0 size.x, ← Rand.range 0 size.y⟩
    if r.canvas.clearBetween me.pos goal then
      let worth := (if me.weary then (if r.canvas.at goal = rivalCoat then 6 else 0) else r.canvas.worth goal) - Vec2.dist me.pos goal / 160
      if best.all fun (_, most) => worth > most then best := some (goal, worth)
  return best.map (·.1)

def Round.sweep (r : @& Round) (me : Body) (goal : Vec2) : Option Vec2 :=
  let ahead := (goal - me.pos).angle + (r.clock.fastFloat / 13).sin * 0.75
  let place := me.pos + Vec2.polar (reach.val * 0.6) ahead
  if [place, Vec2.mix me.pos place 0.55].any fun p => r.canvas.at p != rivalCoat && r.canvas.at p != .wall then some place else none

def Round.prey (r : @& Round) (me : Body) : Option Vec2 :=
  match r.painters.mine with
  | .standing s => if Vec2.dist me.pos s.pos < reach.val && r.canvas.clearBetween me.pos s.pos then some s.pos else none
  | .submerged _ | .burst _ => none

def huntSteps : Pos := 100
def temper : Float := 0.1

def Order.still (dive : Bool) : Order := { walk := .zero, look := none, spray := none, dive }

def Round.stalk (r : @& Round) (me : Body) (prey : Vec2) : Order :=
  let to := (prey - me.pos).unit
  let aside : Vec2 := if r.clock / 45 % 2 = 0 then ⟨-to.y, to.x⟩ else ⟨to.y, -to.x⟩
  let walk := if Vec2.dist me.pos prey > reach.val * 0.6 then (to + aside * (0.5 : Float)).unit else aside
  { walk := walk * rivalPace.val, look := some prey, spray := some prey, dive := false }

def Round.plotOf (r : @& Round) (me : Body) : Rand (Order × Rival) := do
  let onOwn := r.canvas.at me.pos = rivalCoat
  match r.rival with
  | .choosing c =>
    if me.weary && onOwn then return (.still true, .resting c.rest)
    if (r.prey me).isSome && !me.weary && (← Rand.chance rivalAnger.val) then return (.still false, .hunting (c.hunt huntSteps))
    match ← r.pickGoal me with
    | some goal => return (.still onOwn, .heading (c.depart goal (.add 40 (Vec2.dist me.pos goal / 1.5).toUInt32.toNat)))
    | none => return (.still onOwn, .choosing c)
  | .resting s => return (.still true, (s.recover (me.rested || !onOwn)).any)
  | .hunting h =>
    let prey := if me.weary then none else r.prey me
    return (match prey with | some prey => r.stalk me prey | none => .still false, (h.chase prey.isSome).any)
  | .heading h =>
    let spray := if me.tank.val < sprayCost.nat then none else r.sweep me h.goal
    let order : Order := { walk := (h.goal - me.pos).unit * rivalPace.val, look := some (spray.getD h.goal), spray, dive := onOwn && spray.isNone }
    let shelter := onOwn && (me.tank.val < sprayCost.nat || me.stain.share > stainHeavy)
    let provoked := me.stain ≠ .clean && !me.weary && (r.prey me).isSome
    if provoked && (← Rand.chance (rivalAnger.val * temper)) then return (order, .hunting (h.retaliate huntSteps))
    return (order, (h.press (Vec2.dist me.pos h.goal < 12 || shelter)).any)

def Round.plot (r : @& Round) : Rand (Order × Rival) := do
  match r.painters.theirs.body? with
  | some me => r.plotOf me
  | none => return (.still false, .choosing r.rival.forget)

/-- 決める -/
stage decide (action : Action) (r : @& Round) : Rand Decided := do
  let (theirs, rival) ← r.plot
  let trigger := r.trigger.follow action.spray
  return { orders := ⟨action.order trigger r.camera, theirs⟩, trigger, rival }
end Game
