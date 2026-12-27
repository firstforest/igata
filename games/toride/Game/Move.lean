import Game.Decide
namespace Game
open Igata

variable [Tuning]

def loadFor : Side → Pos
  | .mine => .add 1 (loadOf.nat - 1)
  | .theirs => .add 1 (rivalLoad.nat - 1)

def Job.work (job : Job) (side : Side) (arrived : Bool) : Job :=
  match job, arrived with
  | .digging d, _ => (d.dig (loadFor side)).any
  | .walking w, true => .idle w.arrive
  | .heading h, true => .digging (h.arrive (.add 1 (digSteps.nat - 1)))
  | .hauling h, true => .heading h.deliver
  | job, _ => job

def Soldier.act (s : Soldier foes) : Intent foes → Soldier foes
  | .attack _ => s.spend s.arms.rest
  | .arrive => match s.duty with
    | .march m => { s.recover with duty := .guard m.arrive }
    | .guard _ | .chase _ => s.recover
  | .stay | .walk _ => s.recover

def Troop.act (u : Troop foes) (side : Side) (shove : Vec2) (intent : Intent foes) : Troop foes :=
  let step := match intent with
    | .walk goal => (goal - u.pos).unit * (u.kind.pace * pace.val)
    | _ => .zero
  let role := match u.role with
    | .worker job => .worker (job.work side (intent matches .arrive))
    | .soldier s => .soldier (s.act intent)
  { u.moveTo (slideAlongRocks u.pos (u.pos + step + shove * push.val)) with role }

def Troop.delivery (u : Troop foes) (intent : Intent foes) : Nat :=
  match u.role, intent with
  | .worker (.hauling h), .arrive => h.load.val
  | _, _ => 0

def keepReach : Float := 190
def shotSpeed : Float := 7

def Mark.place (foe : Side) (units : @& Crowd foes (Troop own)) : Mark foes → Vec2
  | .unit r => (units.get r).pos
  | .keep => keepPlace foe

def Shot.fly (s : Shot foes) (goal : Vec2) : Option (Shot foes) :=
  if Vec2.dist s.pos goal ≤ shotSpeed then none else some (Located.approach s goal shotSpeed)

def bowShot (u : Troop foes) : Intent foes → Option (Shot foes)
  | .attack mark => match u.role with
    | .soldier { arms := .bow, .. } => some { pos := u.pos, mark, power := Arms.bow.power }
    | _ => none
  | _ => none

def swordSwing (u : Troop foes) : Intent foes → Option (Mark foes × Nat)
  | .attack mark => match u.role with
    | .soldier { arms := .sword, .. } => some (mark, Arms.sword.power)
    | _ => none
  | _ => none

def Forge.finishing : Forge → Option Kind
  | .cold _ => none
  | .working w => if w.left.val = 1 then some w.making else none

def Forge.run (forge : Forge) (room : Bool) : Nat → Forge × Option Kind
  | 0 => (forge, none)
  | steps + 1 => match forge.finishing, forge with
    | _, .cold c => (.cold c, none)
    | some made, .working w => if room then (w.hammer.any, some made) else (forge, none)
    | none, .working w => Forge.run w.hammer.any room steps

/-- 片側が動いた結果 -/
structure Moved (own foes : Array Nat) where
  army : Army own foes
  shots : Array (Shot foes)
  landed : Array (Mark foes × Nat)
  swings : Array (Mark foes × Nat)
  born : Option Kind
  income : Nat
  fired : Bool

def moveSide (side : Side) (army : Army own foes) (shots : Array (Shot foes)) (foes_ : @& Crowd foes (Troop own))
    (grid : @& Grid own) (foeGrid : @& Grid foes) (intents : @& Crowd own (Intent foes)) : Moved own foes :=
  let { units, keep, gold } := army
  let each {α : Type} (f : Troop foes → Intent foes → Option α) : Array α :=
    units.foldRef #[] fun all r u => match f u (intents.get r) with | some a => all.push a | none => all
  let bows := each bowShot
  let swings := each swordSwing
  let income := units.foldRef 0 fun sum r u => sum + u.delivery (intents.get r)
  let watch := if keep.ready then nearestWithin foeGrid (keepPlace side) keepReach else none
  let guard_ : Array (Shot foes) := watch.toArray.map fun (_, r) => { pos := keepPlace side, mark := .unit r, power := 8 }
  let keep := if watch.isSome then keep.spend 40 else keep.recover
  let (forge, born) := keep.forge.run (units.size < mostUnits.nat) haste.nat
  let (shots, landed) := shots.foldl (init := (#[], #[])) fun (going, landed) s =>
    match s.fly (s.mark.place side.other foes_) with
    | some s => (going.push s, landed)
    | none => (going, landed.push (s.mark, s.power))
  { army := {
      units := units.mapRef fun r u => u.act side (grid.awayFromCrowdUnboxed r u.pos 20) (intents.get r)
      keep := { keep with forge }, gold := gold + income }
    shots := shots ++ bows ++ guard_, landed, swings, born, income, fired := !(bows.isEmpty && guard_.isEmpty) }

/-- 動く -/
stage move (c : Commanded) (plans : Plans c.battle.names) : Scene c.battle.names :=
  let armies := c.battle.armies
  let shots := c.battle.shots
  let { grids, intents } := plans
  let mine := moveSide .mine armies.mine shots.mine armies.theirs.units grids.mine grids.theirs intents.mine
  let theirs := moveSide .theirs armies.theirs shots.theirs armies.mine.units grids.theirs grids.mine intents.theirs
  let onTheirs := fun (mark, power) => { side := .theirs, mark, power }
  let onMine := fun (mark, power) => { side := .mine, mark, power }
  { armies := ⟨mine.army, theirs.army⟩, shots := ⟨mine.shots, theirs.shots⟩
    landed := mine.landed.map onTheirs ++ theirs.landed.map onMine
    swings := mine.swings.map onTheirs ++ theirs.swings.map onMine
    born := ⟨mine.born, theirs.born⟩, income := mine.income, fired := mine.fired || theirs.fired }
end Game
