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
  { names := sifted.names, standers := sifted.kept, terrain := b.terrain, grid := .build land.tiles.tileSize sifted.kept }

/-- 見回す -/
stage survey (b : @& Battle) : Ground b.names := b.ground

/-- 持っている物 -/
structure Grasp (names : Array Nat) where
  body : Ref names
  held : Body.Held names

def Grasp.kind (g : Grasp names) : Kind := g.held.cargo.kind

/-- 手の様子 -/
inductive Hands (names : Array Nat)
  /-- 空 -/
  | empty
  /-- 一つ持つ -/
  | one (only : Grasp names)
  /-- 二つ持つ -/
  | two (left right : Grasp names)

def burdenOf (a b : Nat) : Nat := max a b + min a b / 2

namespace Hands
def take : Hands names → Grasp names → Hands names | .empty, g => .one g | .one a, g => .two a g | .two a b, _ => .two a b
def within (bodies : @& Crowd names (Body names)) : Hands names :=
  bodies.foldRef .empty fun hands r body => match body.held? with | some held => hands.take { body := r, held } | none => hands
def load : Hands names → Nat | .empty => 0 | .one g => g.held.load.weight | .two a b => a.held.load.weight + b.held.load.weight
def burden : Hands names → Nat | .empty => 0 | .one g => g.held.load.weight | .two a b => burdenOf a.held.load.weight b.held.load.weight
def trigger : Hands names → Option Trigger | .empty => none | .one g | .two g _ => some g.held.trigger
end Hands

def paceWith : Nat → Float | 0 => 1 | 1 => 0.95 | 2 => 0.85 | 3 => 0.75 | 4 => 0.65 | _ => 0.55
def launchSpeed : Nat → Float | 0 | 1 => 12 | 2 => 10 | 3 => 8.5 | 4 => 7 | _ => 6
def airTime : Nat → Pos | 0 | 1 => 40 | 2 => 36 | 3 => 32 | 4 => 28 | _ => 26
def Route.extraTime : Route → Nat | .straight => 0 | .rolls => 40 | .returns => 60 | .bounces => 40 | .circles => 130

def whirlTurn : Float := 0.17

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

def Grasp.launch (g : Grasp names) (terrain : @& Terrain) (combo : Option Combo) (weight : Nat) (hero : Hero) (dir : Vec2) (aside : Float) : Body.Flying names :=
  let start := hero.pos + dir * hero.level.radius + Vec2.mk (-dir.y) dir.x * aside
  let own := g.kind.route
  let route := (combo.map (·.route own)).getD own
  g.held.throw combo (if terrain.isCliffAt start then hero.pos else start) (dir * (launchSpeed weight * throwSpeed.val)) (.add (airTime weight) route.extraTime)

/-- 投げ出す物 -/
structure Launched (names : Array Nat) where
  body : Ref names
  flying : Body.Flying names

def Hands.launch (hands : Hands names) (terrain : @& Terrain) (hero : Hero) (dir : Vec2) : Array (Launched names) :=
  match hands with
  | .empty => #[]
  | .one g => #[{ body := g.body, flying := g.launch terrain none g.held.load.weight hero dir 0 }]
  | .two a b =>
    let weight := max a.held.load.weight b.held.load.weight
    let apart := (a.kind.radius + b.kind.radius) / 2
    let behind : Vec2 := dir * (-1 : Float)
    let along (toward : Vec2) := Combo.of a.kind b.kind (toward.angle + whirlTurn * (airTime weight).val.fastFloat + whirlTurn * Route.circles.extraTime.fastFloat)
    let (first, second) := match along dir with
      | .whirl _ => (a.launch terrain (some (along dir)) weight hero dir 0, b.launch terrain (some (along behind)) weight hero behind 0)
      | combo@.bomb | combo@.bounce | combo@.boomerang | combo@.swift | combo@.twin =>
        let pulled := combo.pull a.held.load.weight b.held.load.weight
        (a.launch terrain (some combo) pulled hero dir (-apart), b.launch terrain (some combo) pulled hero dir apart)
    #[{ body := a.body, flying := first }, { body := b.body, flying := second }]

def Body.tryHold (level : Level) (trigger : Trigger) : Body names → Option (Body.Held names)
  | .prowling p => if light : p.species.heft p.health ≤ level.val then some (p.seize trigger level light) else none
  | .lying l => if light : l.thing.weight ≤ level.val then some (l.lift trigger level light) else none
  | _ => none

def Ground.inReach (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := ground.around (hero.level.radius + arm.val) hero.pos
def Ground.pointedAt (ground : @& Ground bodies) (hero : Hero) (place : Vec2) : Option (Stander bodies) :=
  Ground.nearestBy ((ground.inReach hero).filter (·.covers place)) place
def Ground.graspable (ground : @& Ground bodies) (hero : Hero) : Array (Stander bodies) := (ground.inReach hero).filter (·.weight ≤ hero.level.val)
def Ground.handiest (ground : @& Ground bodies) (hero : Hero) : Option (Stander bodies) := Ground.nearestBy (ground.graspable hero) hero.pos

def Ground.uprootable (ground : @& Ground bodies) (hero : Hero) (trigger : Trigger) (place : Vec2) : Option Uproot := do
  let wall ← ground.terrain.wallAt place
  let near := Vec2.dist hero.pos (ground.terrain.closest wall.heart hero.pos) < hero.level.radius + arm.val
  if light : Thing.wall.weight ≤ hero.level.val then if near then some { wall, trigger, grip := hero.level, light } else none else none

/-- 掴もうとする相手 -/
inductive Choice (bodies : Array Nat)
  /-- 立っている物 -/
  | body (stander : Stander bodies)
  /-- 壁 -/
  | wall (uproot : Uproot)

def Aiming.gaze (aiming : Aiming) (camera : Camera) (hero : Hero) : Vec2 :=
  match aiming with
  | .ahead _ => hero.pos + hero.facing.unit * (hero.level.radius + arm.val * 0.8)
  | .cursor place => camera.toWorld place

def Ground.choose (ground : @& Ground bodies) (hero : Hero) (trigger : Trigger) (pointed : Option Vec2) (gaze : Vec2) : Option (Choice bodies) :=
  (pointed.bind (ground.pointedAt hero)).map .body
    <|> (pointed.bind (ground.uprootable hero trigger)).map .wall
    <|> (ground.handiest hero).map .body
    <|> (if pointed.isNone then ground.uprootable hero trigger gaze else none).map .wall
    <|> (Ground.nearestBy (ground.inReach hero) hero.pos).map .body

def Handled.throw (h : Handled names) (terrain : @& Terrain) (hands : Hands names) (dir : Vec2) : Handled names :=
  let weight := hands.load
  let gust : Blast := { pos := h.hero.pos, reach := h.hero.level.radius + 50 + 14 * weight.fastFloat, power := powerOf (min topLevel weight) / 4 }
  let bodies := (hands.launch terrain h.hero dir).foldl (init := h.bodies) fun all l => all.set l.body (.flying l.flying)
  { h with hero := { h.hero with facing := dir }, gust := some gust, bodies, said := h.said.push (.throw weight gust) }

def Handled.reach (h : Handled names) (trigger : Trigger) (ground : @& Ground names) (pointed : Option Vec2) (gaze : Vec2) : Handled names :=
  match ground.choose h.hero trigger pointed gaze with
  | some (.wall uproot) => { h with uproot := some uproot, said := h.said.push (.uproot (ground.terrain.tiles.center uproot.wall.heart)) }
  | some (.body s) => match (h.bodies.get s.body).tryHold h.hero.level trigger with
    | some held => { h with bodies := h.bodies.set s.body (.held held), said := h.said.push .grab }
    | none => { h with said := h.said.push (.tooHeavy s.body.name) }
  | none => h

/-- 掴む、離して投げる -/
stage handle (action : Action) (b : Battle) (ground : @& Ground b.names) : Handled b.names :=
  let hero := if action.walk.len2 > 0 then { b.hero with facing := action.walk } else b.hero
  let hands := Hands.within b.bodies
  let aiming := b.aiming.follow action (hands.trigger <|> b.awaiting.map (·.trigger))
  let pulled := action.pulled b.camera
  let gaze := aiming.gaze b.camera hero
  let kept : Handled b.names := { hero, bodies := b.bodies, step := action.walk * (heroSpeed.val * paceWith hands.burden), aiming, said := #[] }
  match hands.trigger, pulled <|> b.awaiting with
  | some trigger, _ => if action.keeps trigger then
      match hands, action.second b.camera with
      | .one _, some .nearest => kept.reach trigger ground none gaze
      | .one _, some (.at spot) => kept.reach trigger ground (some spot) gaze
      | _, _ => kept
    else
      let aimed := if action.mouse.isSome && action.clicked.isNone then aiming else b.aiming
      { kept.throw ground.terrain hands (aimed.direction b.camera ground hero) with awaiting := pulled }
  | none, some (.mouse spot) => kept.reach .mouse ground (some spot) gaze
  | none, some .button => { kept with aiming := aiming.byKey }.reach .button ground none gaze
  | none, none => kept
end Game
