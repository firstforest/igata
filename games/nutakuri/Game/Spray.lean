import Game.Walk
namespace Game
open Igata

variable [Tuning]

def nearestLanding : Float := 34

def Painter.Standing.launch (s : Painter.Standing) (goal : Vec2) : Rand Drop := do
  let far := max nearestLanding (min reach.val (Vec2.dist s.pos goal)) * (← Rand.range (1 - scatter.val) (1 + scatter.val * 0.5))
  let stride := Vec2.polar dropSpeed.val (s.facing.angle + (← Rand.range (-scatter.val) scatter.val))
  let flight : Pos := .add 1 (far / dropSpeed.val).toUInt32.toNat
  return { pos := s.pos + s.facing * (16 : Float), side := .mine, stride, flight, left := flight }

/-- 撃つ -/
stage spray (action : Action) (r : @& Round) (w : Walked) : Rand Sprayed := do
  match w.painter, action.spray with
  | .standing s, some aimed =>
    if s.cooldown.isSome then return { painter := .standing s, shot := none, dry := false }
    match s.tank.spend? sprayCost.nat with
    | none => return { painter := .standing s, shot := none, dry := aimed matches .began _ }
    | some left =>
      let shot ← s.launch (r.camera.toWorld (Aimed.place aimed))
      return { painter := .standing (s.shoot left (.add 1 (sprayEvery.nat - 1))), shot := some shot, dry := false }
  | painter, _ => return { painter, shot := none, dry := false }

def Drop.fly (d : Drop) (canvas : @& Canvas) : Except Vec2 Drop :=
  let next := d.pos + d.stride
  if canvas.at next = .wall then .error d.pos else match d.tick with
    | some d => .ok (d.moveTo next)
    | none => .error next

def spatter (side : Side) (center : Vec2) : Rand (Array Splat) := do
  let size := splatSize.val
  let turn ← Rand.range 0 6.2832
  let mut all : Array Splat := #[{ side, center, radius := size * (← Rand.range 0.85 1.1) }]
  for k in [0:4] do
    let away := size * (← Rand.range 0.9 1.45)
    all := all.push { side, center := center + Vec2.polar away (turn + k.fastFloat * 1.57), radius := size * (← Rand.range 0.18 0.42) }
  return all

/-- 飛ぶ -/
stage fly (r : @& Round) (s : @& Sprayed) : Rand Flown := do
  let mut drops := #[]
  let mut landed := #[]
  let mut dripped := #[]
  for d in r.drops ++ s.shot.toArray do
    match d.fly r.canvas with
    | .ok d =>
      drops := drops.push d
      if d.left.val % 3 = 0 then dripped := dripped.push { side := d.side, center := d.pos, radius := 9 }
    | .error place => landed := landed ++ (← spatter d.side place)
  return { drops, landed, dripped }
end Game
