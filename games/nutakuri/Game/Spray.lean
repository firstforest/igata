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
  for d in r.drops ++ s.shots do
    match d.fly r.canvas with
    | .ok d =>
      drops := drops.push d
      if d.left.val % 3 = 0 then dripped := dripped.push { side := d.side, center := d.pos, radius := 9 }
    | .error place => landed := landed ++ (← spatter d.side place)
  return { drops, landed, dripped }
end Game
