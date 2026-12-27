import Game.Phase
import Game.Actions
import Game.Tuning
namespace Game
open Igata

variable [Tuning]

/-- カエルが動いた結果 -/
structure Moved where
  /-- カエル -/
  frog : Frog
  /-- 跳びたい気持ちの残り -/
  wish : Option Pos
  /-- 今のステップ -/
  clock : Nat
  /-- 足で起きたこと -/
  feet : List Cue

/-- 動いた後の虫 -/
structure Swarm where
  /-- 虫 -/
  bugs : List Bug

structure Air where
  field : Field
  clock : Nat
  toward : Option Side
  holding : Bool

def Frog.foot (pos : Vec2) : Vec2 := pos + ⟨0, Frog.half.y⟩

def riseFrom (a : Air) (r : Frog.Rising) : Frog :=
  let r := r.steer a.toward runSpeed (airGrip.val)
  let slid := a.field.slide Frog.half r.pos r.run
  let r := if slid.blocked then r.halt else r
  let held := r.leap = .bounce || a.holding
  let speed := r.speed - gravity.val * (if held then 1 else release.val)
  let here : Vec2 := ⟨slid.x, r.pos.y⟩
  let dy := -(max 0 speed)
  match a.field.ceiling? Frog.half here dy with
  | some top => .falling (r.bump ⟨slid.x, top + Frog.half.y⟩)
  | none => (r.climb ⟨slid.x, r.pos.y + dy⟩ speed).any

def fallFrom (a : Air) (f : Frog.Falling) : Frog × List Cue :=
  let f := f.steer a.toward runSpeed airGrip.val
  let slid := a.field.slide Frog.half f.pos f.run
  let f := if slid.blocked then f.halt else f
  let speed := min fallLimit.val (f.speed + gravity.val)
  let here : Vec2 := ⟨slid.x, f.pos.y⟩
  match a.field.perch? a.clock Frog.half here speed with
  | some (.stand on top) => let pos : Vec2 := ⟨slid.x, top - Frog.half.y⟩; (.standing (f.land pos on), if f.speed > 3 then [.land (Frog.foot pos)] else [])
  | some (.spring top) => let pos : Vec2 := ⟨slid.x, top - Frog.half.y⟩; (.rising (f.bounce pos springSpeed.val), [.spring (Frog.foot pos)])
  | none => (.falling (f.drop ⟨slid.x, f.pos.y + speed⟩ speed), [])

def standFrom (a : Air) (s : Frog.Standing) : Frog × List Cue :=
  let s := s.steer a.toward runSpeed grip.val
  let carried : Vec2 := match s.on with | .ground => .zero | .lift l => l.carry a.clock
  let slid := a.field.slide Frog.half s.pos (s.run + carried.x)
  let s := if slid.blocked then s.halt else s
  let here : Vec2 := match s.on with
    | .ground => ⟨slid.x, s.pos.y⟩
    | .lift l => ⟨slid.x, (l.pos a.clock).y - Frog.half.y⟩
  if a.field.buried Frog.half here then (.falling (s.slip s.pos (.add 1 (graceSteps.nat - 1))), []) else
    match a.field.perch? a.clock Frog.half here 1 with
    | some (.stand on top) => (.standing (s.stay ⟨here.x, top - Frog.half.y⟩ on), [])
    | some (.spring top) => let pos : Vec2 := ⟨here.x, top - Frog.half.y⟩; (.rising (s.bounce pos springSpeed.val), [.spring (Frog.foot pos)])
    | none => (.falling (s.slip here (.add 1 (graceSteps.nat - 1))), [])

def Frog.takeOff? : Frog → Option Frog.Rising
  | .standing s => some (s.jump jumpSpeed.val)
  | .falling f => if inTime : f.grace.isSome then some (f.jump inTime jumpSpeed.val) else none
  | .rising _ => none

/-- カエルが動く -/
stage move (action : Action) (trip : @& Trip) : Moved :=
  let wish := if action.jump = some .began then some (.add 1 (wishSteps.nat - 1)) else trip.wish.bind Pos.pred?
  let clock := trip.clock + 1
  let a : Air := { field := trip.field, clock, toward := Side.of? action.run.x, holding := action.jump.isSome }
  let rise (r : Frog.Rising) (wish : Option Pos) (feet : List Cue) : Moved := { frog := riseFrom a r, wish, clock, feet }
  match wish.bind fun _ => trip.frog.takeOff? with
  | some r => rise r none [.jump (Frog.foot r.pos)]
  | none => match trip.frog with
    | .rising r => rise r wish []
    | .standing s => let (frog, feet) := standFrom a s; { frog, wish, clock, feet }
    | .falling f => let (frog, feet) := fallFrom a f; { frog, wish, clock, feet }

def Ladybug.walk (l : Ladybug) (field : Field) : Ladybug :=
  let slid := field.slide Bug.half l.pos (l.facing.sign * bugSpeed.val)
  let ahead := field.tileAt (cellFrom (slid.x + l.facing.sign * Bug.half.x)) (cellFrom (l.pos.y + Bug.half.y + 1))
  if slid.blocked || !(ahead matches .soil | .branch) then { l with facing := l.facing.opposite } else l.moveTo ⟨slid.x, l.pos.y⟩

def Hopper.hop (h : Hopper) (field : Field) : Hopper :=
  match h with
  | .crouching c => (c.crouch hopSpeed.val).any
  | .leaping l =>
    let speed := min fallLimit.val (l.speed + gravity.val)
    let slid := field.slide Bug.half l.pos (l.facing.sign * bugSpeed.val * 1.8)
    let here : Vec2 := ⟨slid.x, l.pos.y⟩
    match if speed > 0 then field.tilePerch? Bug.half here speed else none with
    | some perch => .crouching (l.land ⟨slid.x, perch.top - Bug.half.y⟩ 46)
    | none =>
      match if speed < 0 then field.ceiling? Bug.half here speed else none with
      | some top => .leaping (l.fly ⟨slid.x, top + Bug.half.y⟩ 0)
      | none => .leaping (l.fly ⟨slid.x, l.pos.y + speed⟩ speed)

/-- 虫が動く -/
stage crawl (trip : @& Trip) : Swarm :=
  let field := trip.field
  let depth := field.size.y + tile
  { bugs := (trip.bugs.map fun
      | .ladybug l => .ladybug (l.walk field)
      | .hopper h => .hopper (h.hop field)).filter (·.pos.y < depth) }
end Game
