import Game.Walk
namespace Game
open Igata

variable [Tuning]

def nearestLanding : Float := 34
def muzzle : Float := 16

def Painter.Standing.launch (s : Painter.Standing) (side : Side) (goal : Vec2) : Rand Drop := do
  let far := max nearestLanding (min reach.val (Vec2.dist s.pos goal)) * (← Rand.range (1 - scatter.val) (1 + scatter.val * 0.5))
  let stride := Vec2.polar dropSpeed.val (s.facing.angle + (← Rand.range (-scatter.val) scatter.val))
  let flight : Pos := .add 1 (((far - muzzle) / dropSpeed.val + 0.5).toUInt32.toNat - 1)
  return { pos := s.pos + s.facing * muzzle, side, stride, flight, left := flight }

/-- 引き金を引いた結果 -/
inductive Pulled
  | idle
  | empty
  | shot (painter : Painter.Standing) (drop : Drop)

def restAfterShot : Side → Pos
  | .mine => .add 1 (sprayEvery.nat - 1)
  | .theirs => .add 1 (rivalSprayEvery.nat - 1)

def Painter.pull (p : Painter) (side : Side) (o : Order) : Rand Pulled := do
  match p, o.spray with
  | .standing s, some goal =>
    if s.cooldown.isSome then return .idle
    match s.tank.spend? sprayCost.nat with
    | none => return .empty
    | some left => return .shot (s.shoot left (restAfterShot side)) (← s.launch side goal)
  | _, _ => return .idle

/-- 撃つ -/
stage spray (d : @& Decided) (w : @& Walked) : Rand Sprayed := do
  let pulled ← Both.ofM fun side => (w.painters.get side).pull side (d.orders.get side)
  return {
    painters := .of fun side => match pulled.get side with | .shot painter _ => .standing painter | .idle | .empty => w.painters.get side
    shots := #[Side.mine, .theirs].filterMap fun side => match pulled.get side with | .shot _ drop => some drop | .idle | .empty => none
    dry := pulled.mine matches .empty }

/-- インクの行き先 -/
inductive Flight
  | going (drop : Drop)
  | landed (place : Vec2)
  | struck (place : Vec2)

def bodyRadius : Float := 17

def nearestOn (start goal p : Vec2) : Vec2 :=
  let along := goal - start
  let len2 := along.len2
  if len2 = 0 then start else
    let to := p - start
    start + along * min 1 (max 0 ((to.x * along.x + to.y * along.y) / len2))

def Drop.tail (d : Drop) : Vec2 := if d.left = d.flight then d.pos - d.stride.unit * muzzle else d.pos

def Drop.fly (d : Drop) (canvas : @& Canvas) (foe : @& Painter) : Flight :=
  let next := d.pos + d.stride
  let struck : Option Vec2 := match foe with
    | .standing s => if Vec2.dist s.pos (nearestOn d.tail next s.pos) < bodyRadius then some s.pos else none
    | .submerged _ | .burst _ => none
  if let some place := struck then .struck place else if canvas.at next = .wall then .landed d.pos else match d.tick with
    | some d => .going (d.moveTo next)
    | none => .landed next

def spatter (side : Side) (center : Vec2) (size : Float) : Rand (Array Splat) := do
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
  let mut struck : Array Side := #[]
  for d in r.drops ++ s.shots do
    match d.fly r.canvas (s.painters.get d.side.other) with
    | .going d =>
      drops := drops.push d
      if d.left.val % 3 = 0 then dripped := dripped.push { side := d.side, center := d.pos, radius := 9 }
    | .landed place => landed := landed ++ (← spatter d.side place splatSize.val)
    | .struck place =>
      struck := struck.push d.side.other
      landed := landed ++ (← spatter d.side place splatSize.val)
  return { drops, landed, dripped, hits := .of fun side => (struck.filter (· = side)).size }

/-- 浴びる -/
stage suffer (s : @& Sprayed) (f : @& Flown) : Rand Smeared := do
  let after := Both.of (f := fun _ => Painter × Option Vec2) fun side => match s.painters.get side with
    | .standing p => if f.hits.get side = 0 then (.standing p, none) else
      match p.smear (f.hits.get side * stainPerHit.nat) (.add 1 (awaySteps.nat - 1)) with
      | .standing q => (.standing q, none)
      | .burst b => (.burst b, some p.pos)
    | other => (other, none)
  let popped : Array Popped := #[Side.mine, .theirs].filterMap fun side => (after.get side).2.map fun place => { side, place }
  let mut bursts := #[]
  for p in popped do bursts := bursts ++ (← spatter p.side.other p.place burstSize.val)
  return { painters := .of fun side => (after.get side).1, popped, bursts }
end Game
