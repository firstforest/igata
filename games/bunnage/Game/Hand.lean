import Game.Stage
namespace Game
open Igata

variable [Tuning]

def biteOf (p : Body.Prowling names) : Nat :=
  match p.mind with
  | .dazed _ | .windup _ => 0
  | _ => p.species.bite

def Body.stander (r : Ref names) : Body names → Option (Stander names)
  | .prowling p => some { pos := p.pos, body := r, kind := .foe p.species, weight := p.species.heft p.health, bite := biteOf p, gate := false }
  | .lying l => some { pos := l.pos, body := r, kind := .thing l.thing, weight := l.thing.weight, bite := 0, gate := l.origin.seed?.any (·.seed.gate) }
  | _ => none

def Battle.ground (b : @& Battle) : Ground b.names :=
  let sifted := b.bodies.sift fun r body => match body.stander r with
    | some s => .stay s
    | none => .leave ()
  { names := sifted.names, standers := sifted.kept, grid := .build land.tiles.tileSize sifted.kept }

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
def Route.extraTime : Route → Nat | .straight => 0 | .rolls => 40 | .returns => 60 | .bounces => 40

def Battle.camera (b : Battle) : Camera := { b.eye with zoom := b.eye.zoom * zoom.val }.within land.tiles.area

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

def Aiming.direction (aiming : Aiming) (camera : Camera) (ground : @& Ground names) (hero : Hero) : Vec2 :=
  match aiming with
  | .ahead _ => aimed ground hero
  | .cursor place => hero.toward (camera.toWorld place)

def Body.Held.launch (h : Body.Held names) (hero : Hero) (dir : Vec2) : Body.Flying names :=
  let weight := h.load.weight
  let start := hero.pos + dir * hero.level.radius
  h.throw (if isCliffAt start then hero.pos else start) (dir * (launchSpeed weight * throwSpeed.val)) (.add (airTime weight) h.cargo.kind.route.extraTime)

def Body.tryHold (level : Level) (trigger : Trigger) : Body names → Option (Body.Held names)
  | .prowling p => if light : p.species.heft p.health ≤ level.val then some (p.seize trigger level light) else none
  | .lying l => if light : l.thing.weight ≤ level.val then some (l.lift trigger level light) else none
  | _ => none

def Ground.inReach (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := ground.around (hero.level.radius + arm.val) hero.pos
def Ground.pointedAt (ground : @& Ground bodies) (hero : Hero) (place : Vec2) : Option (Stander bodies) :=
  Ground.nearestBy ((ground.inReach hero).filter fun s => Vec2.dist s.pos place < s.radius + 8) place
def Ground.graspable (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := (ground.inReach hero).filter (·.weight ≤ hero.level.val)
def Ground.handiest (ground : @& Ground bodies) (hero : Hero) : Option (Stander bodies) := Ground.nearestBy (ground.graspable hero) hero.pos

def Handled.throw (h : Handled names) (g : Grasp names) (dir : Vec2) : Handled names :=
  let weight := g.held.load.weight
  let gust : Blast := { pos := h.hero.pos, reach := h.hero.level.radius + 50 + 14 * weight.fastFloat, power := powerOf weight / 4 }
  { h with hero := { h.hero with facing := dir }, gust := some gust, bodies := h.bodies.set g.body (.flying (g.held.launch h.hero dir)), said := h.said.push (.throw weight gust) }

def Handled.reach (h : Handled names) (trigger : Trigger) (ground : @& Ground names) (pointed : Option Vec2) : Handled names :=
  match pointed.bind (ground.pointedAt h.hero) <|> ground.handiest h.hero <|> Ground.nearestBy (ground.inReach h.hero) h.hero.pos with
  | some s => match (h.bodies.get s.body).tryHold h.hero.level trigger with
    | some held => { h with bodies := h.bodies.set s.body (.held held), said := h.said.push .grab }
    | none => { h with said := h.said.push (.tooHeavy s.body.name) }
  | none => h

/-- 掴む、離して投げる -/
stage handle (action : Action) (b : Battle) (ground : @& Ground b.names) : Handled b.names :=
  let hero := if action.walk.len2 > 0 then { b.hero with facing := action.walk } else b.hero
  let grasp := graspIn b.bodies
  let pace := match grasp with | some g => paceWith g.held.load.weight | none => 1
  let aiming := b.aiming.follow action (grasp.map (·.held.trigger) <|> b.awaiting.map (·.trigger))
  let pulled := action.pulled b.camera
  let kept : Handled b.names := { hero, bodies := b.bodies, step := action.walk * (heroSpeed.val * pace), aiming, said := #[] }
  match grasp, pulled <|> b.awaiting with
  | some g, _ => if action.keeps g.held.trigger then kept else
    let aimed := if action.mouse.isSome && action.clicked.isNone then aiming else b.aiming
    { kept.throw g (aimed.direction b.camera ground hero) with awaiting := pulled }
  | none, some (.mouse spot) => kept.reach .mouse ground (some spot)
  | none, some .button => { kept with aiming := aiming.byKey }.reach .button ground none
  | none, none => kept
end Game
