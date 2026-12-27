import Game.Stage
import Game.Hand
namespace Game
open Igata

variable [Tuning]

/-- 命じる -/
stage command (heard : Ui.Received DeskAct Action) (b : Battle) : Commanded :=
  let b := { b with clock := b.clock + 1 }
  let (b, pressed) := match heard.act with | some act => b.press act | none => (b, #[])
  let (b, handled) := b.handle heard.rest
  { battle := b.plot, said := pressed ++ handled }

def nearestWithin (grid : @& Grid names) (p : Vec2) (reach : Float) (visible : Vec2 → Bool := fun _ => true) : Option (Float × Ref names) :=
  grid.foldNear p reach none fun best r q =>
    let d := Vec2.dist2 p q
    if best.any (fun b => b.1 < d || (b.1 == d && b.2.isBefore r)) || !visible q then best else some (d, r)

def Soldier.target (s : Soldier names) (pos : Vec2) (foe : Side) (foes : @& Grid names) : Option (Mark names × Vec2 × Float) :=
  let seen := (nearestWithin foes pos s.arms.sight (clearBetween pos)).map fun (_, r) => (.unit r, foes.pos r, s.arms.reach)
  let keep := keepPlace foe
  seen <|> if Vec2.dist pos keep < s.arms.sight + keepRadius then some (.keep, keep, s.arms.reach + keepRadius) else none

def fight (pos : Vec2) (reload : Bool) : Option (Mark names × Vec2 × Float) → Option (Intent names)
  | none => none
  | some (mark, place, reach) =>
    if Vec2.dist pos place > reach then some (.walk place) else some (if reload then .attack mark else .stay)

/-- 追う相手までの道 -/
abbrev Trails (foes : Array Nat) := Crowd foes (Option Way)

def trailsOf (units : @& Crowd names (Troop foes)) (grid : @& Grid foes) : Trails foes :=
  units.foldRef (.fill foes none) fun trails _ u => match u.quarry with
    | some target => if (trails.get target).isSome || clearBetween u.pos (grid.pos target) then trails else trails.set target (some (.to (grid.pos target)))
    | none => trails

def Soldier.intend (s : Soldier names) (pos : Vec2) (foe : Side) (foes : @& Grid names) (trails : @& Trails names) : Intent names :=
  match s.duty with
  | .guard _ => (fight pos s.ready (s.target pos foe foes)).getD .stay
  | .march m =>
    let onward : Intent names := if Vec2.dist pos m.way.goal < m.room then .arrive else .walk (m.way.heading pos)
    match m.manner with
    | .hurrying => onward
    | .fighting => (fight pos s.ready (s.target pos foe foes)).getD onward
  | .chase c =>
    match trails.get c.target with
    | some way => if clearBetween pos (foes.pos c.target) then direct c.target else .walk (way.heading pos)
    | none => direct c.target
where
  direct (target : Ref names) : Intent names := (fight pos s.ready (some (.unit target, foes.pos target, s.arms.reach))).getD .stay

def Job.intend (job : Job) (pos : Vec2) (side : Side) : Intent names :=
  let toward (way : @& Way) (room : Float) : Intent names := if Vec2.dist pos way.goal < room then .arrive else .walk (way.heading pos)
  match job with
  | .idle _ | .digging _ => .stay
  | .walking w => toward w.way w.room
  | .heading h => toward h.ore.road 28
  | .hauling _ => toward (roadHome side) (keepRadius + 10)

/-- 決める -/
stage decide (c : @& Commanded) : Plans c.battle.names :=
  let armies := c.battle.armies
  let grids : Both fun side => Grid (c.battle.names.get side) := .of fun side => .build 40 (armies.get side).units
  { grids, intents := .of fun side =>
      let trails := trailsOf (armies.get side).units (grids.get side.other)
      (armies.get side).units.map fun u => match u.role with
      | .worker job => job.intend u.pos side
      | .soldier s => s.intend u.pos side.other (grids.get side.other) trails }
end Game
