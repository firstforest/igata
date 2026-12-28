import Game.Decide
namespace Game
open Igata

variable [Tuning]

def Canvas.slide (c : @& Canvas) (start goal : Vec2) : Vec2 :=
  if c.hasRoom goal then goal
  else if c.hasRoom ⟨goal.x, start.y⟩ then ⟨goal.x, start.y⟩
  else if c.hasRoom ⟨start.x, goal.y⟩ then ⟨start.x, goal.y⟩
  else start

def Cell.paceFor (side : Side) : Cell → Float
  | .wall | .floor none => 1
  | .floor (some coat) => if coat = side then onOwn.val else onOther.val

def Order.heading (o : Order) (pos facing : Vec2) : Vec2 :=
  match o.look with
  | some place => let to := place - pos; if to.len > 1 then to.unit else facing
  | none => if o.walk.len2 > 0 then o.walk.unit else facing

def Painter.Standing.tryDive (s : Painter.Standing) (side : Side) (canvas : Canvas) : Painter :=
  if onOwn : canvas.at s.pos = .floor (some side) then .submerged (s.sink side canvas onOwn) else .standing s

def Painter.walk (p : Painter) (side : Side) (o : Order) (canvas : Canvas) : Painter :=
  let going (start : Vec2) (pace : Float) : Vec2 := canvas.slide start (start + o.walk * (walkSpeed.val * pace))
  match p with
  | .standing s =>
    let s := (s.ready.face (o.heading s.pos s.facing)).refill standingRefill.nat
    let s := s.moveTo (going s.pos ((canvas.at s.pos).paceFor side))
    if o.dive then s.tryDive side canvas else .standing s
  | .submerged s =>
    let s := ((s.ready.face (o.heading s.pos s.facing)).refill divingRefill.nat).rinse rinseSpeed.nat
    let s := s.moveTo (going s.pos diving.val)
    if o.dive && canvas.at s.pos = .floor (some side) then .submerged s else .standing s.surface
  | .burst b => (b.gather (atelier.startOf side).center side.inward).any

def crossingOf (side : Side) (before after : Painter) (clock : Nat) : Array Cue :=
  let heard : Array Cue := if side = .theirs then #[] else match before, after with
    | .standing _, .submerged _ => #[.sink]
    | .submerged b, .submerged a => if a.tank = .full ∧ b.tank ≠ .full then #[.filled] else #[]
    | .submerged _, .standing _ => #[.surface]
    | _, _ => #[]
  match before, after with
  | .submerged b, .submerged a => if clock % 4 = 0 && Vec2.dist b.pos a.pos > 0.1 then heard.push (.ripple side a.pos) else heard
  | _, _ => heard

/-- 動く -/
stage walk (d : @& Decided) (r : @& Round) : Walked :=
  let painters := Both.of fun side => (r.painters.get side).walk side (d.orders.get side) r.canvas
  let sides := #[Side.mine, .theirs]
  { painters, crossing := sides.flatMap fun side => crossingOf side (r.painters.get side) (painters.get side) r.clock
    returned := sides.filter fun side => r.painters.get side matches .burst _ && painters.get side matches .standing _ }
end Game
