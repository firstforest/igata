import Game.Stage
import Game.Actions
namespace Game
open Igata

variable [Tuning]

def biteOf (p : Body.Prowling names) : Nat :=
  match p.mind with
  | .dazed _ | .windup _ => 0
  | _ => p.species.bite

def Body.stander (r : Ref names) : Body names → Option (Stander names)
  | .prowling p => some { pos := p.pos, body := r, kind := .foe p.species, weight := p.species.heft p.health, bite := biteOf p, gate := false }
  | .lying l => some { pos := l.pos, body := r, kind := .thing l.thing, weight := l.thing.weight, bite := 0, gate := l.seed.any (·.seed.gate) }
  | _ => none

def Battle.ground (b : @& Battle) : Ground b.names :=
  let sifted := b.bodies.sift fun r body => match body.stander r with
    | some s => .stay s
    | none => .leave ()
  { names := sifted.names, standers := sifted.kept, grid := .build tile sifted.kept }

/-- 見回す -/
stage survey (b : @& Battle) : Ground b.names := b.ground

/-- 持っている物 -/
structure Grasp (names : Array Nat) where
  body : Ref names
  held : Body.Held names

def graspIn (bodies : @& Crowd names (Body names)) : Option (Grasp names) :=
  bodies.foldRef none fun found r body => found <|> body.held?.map fun held => { body := r, held }

def paceWith : Nat → Float | 0 | 1 => 0.95 | 2 => 0.85 | 3 => 0.75 | 4 => 0.65 | _ => 0.55
def launchSpeed : Nat → Float | 0 | 1 => 12 | 2 => 10 | 3 => 8.5 | 4 => 7 | _ => 6
def airTime : Nat → Pos | 0 | 1 => 40 | 2 => 36 | 3 => 32 | 4 => 28 | _ => 26
def rolling : Kind → Nat | .thing .boulder => 18 | _ => 0

def Battle.camera (b : Battle) : Camera := { b.eye with zoom := b.eye.zoom * zoom.val }.within { corner := .zero, size := landSize }

def aimed (ground : @& Ground names) (hero : Hero) : Vec2 :=
  let within := (assist.val * 3.14159265 / 180).cos
  let ahead := (ground.around 420 hero.pos).filter fun s => s.isFoe &&
    let to := (s.pos - hero.pos).unit
    to.x * hero.facing.x + to.y * hero.facing.y ≥ within
  match Ground.nearestBy ahead hero.pos with
  | some s => (s.pos - hero.pos).unit
  | none => hero.facing

def Hero.toward (hero : Hero) (place : Vec2) : Vec2 :=
  if Vec2.dist hero.pos place < 1 then hero.facing else (place - hero.pos).unit

def Body.Held.launch (h : Body.Held names) (hero : Hero) (dir : Vec2) : Body.Flying names :=
  let weight := h.load.weight
  let start := hero.pos + dir * hero.level.radius
  h.throw (if (Spot.under start).isCliff then hero.pos else start) (dir * (launchSpeed weight * throwSpeed.val)) (.add (airTime weight) (rolling h.cargo.kind))

def Body.tryHold (level : Level) : Body names → Option (Body.Held names)
  | .prowling p => if light : p.species.heft p.health ≤ level.val then some (p.seize level light) else none
  | .lying l => if light : l.thing.weight ≤ level.val then some (l.lift level light) else none
  | _ => none

def Ground.inReach (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := ground.around (hero.level.radius + arm.val) hero.pos
def Ground.pointedAt (ground : @& Ground bodies) (hero : Hero) (place : Vec2) : Option (Stander bodies) :=
  Ground.nearestBy ((ground.inReach hero).filter fun s => Vec2.dist s.pos place < s.radius + 8) place
def Ground.graspable (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := (ground.inReach hero).filter (·.weight ≤ hero.level.val)
def Ground.handiest (ground : @& Ground bodies) (hero : Hero) : Option (Stander bodies) := Ground.nearestBy (ground.graspable hero) hero.pos

/-- 掴む、投げる -/
stage handle (action : Action) (b : Battle) (ground : @& Ground b.names) : Handled b.names :=
  let hero := if action.walk.len2 > 0 then { b.hero with facing := action.walk } else b.hero
  let grasp := graspIn b.bodies
  let pace := match grasp with | some g => paceWith g.held.load.weight | none => 1
  let step := action.walk * (heroSpeed.val * pace)
  let still (said : Array Cue) : Handled b.names := { hero, bodies := b.bodies, step, said }
  match action.toward with
  | none => still #[]
  | some toward =>
    let place := match toward with | .cursor place => some (b.camera.toWorld place) | .ahead => none
    match grasp with
    | some g =>
      let dir := match place with | some place => hero.toward place | none => aimed ground hero
      { hero := { hero with facing := dir }, bodies := b.bodies.set g.body (.flying (g.held.launch hero dir)), step, said := #[.throw g.held.load.weight] }
    | none =>
      match place.bind (ground.pointedAt hero) <|> ground.handiest hero <|> Ground.nearestBy (ground.inReach hero) hero.pos with
      | some s => match (b.bodies.get s.body).tryHold hero.level with
        | some held => { hero, bodies := b.bodies.set s.body (.held held), step, said := #[.grab] }
        | none => still #[.tooHeavy s.body.name]
      | none => still #[]
end Game
