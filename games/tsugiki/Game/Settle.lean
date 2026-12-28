import Game.Strike
namespace Game
open Igata

variable [Tuning]

def blowsOn (foes : @& Crowd names Enemy.Alive) (hits : @& Crowd names Hit) : Array Blow :=
  foes.foldRef (init := #[]) fun blows r e =>
    let h := hits.get r
    if h.power > 0 then blows.push { foe := r.name, pos := e.pos, power := h.power } else blows

/-- 受ける -/
stage suffer (s : @& Scene names) (blows : @& Blows names) : Toll names where
  foes := s.foes.sift fun r e => match e.suffer (blows.foes.get r) with
    | .alive e => .stay e
    | .fallen f => .leave f
  hero := s.hero.suffer blows.hero
  blows := blowsOn s.foes blows.foes

/-- 主人公のそばの物を拾い、少し離れた物は引き寄せる -/
def pick [Located α] (hero : Vec2) (pull : Float) (things : Array α) : Array α × Array α :=
  things.foldl (init := (#[], #[])) fun (rest, taken) a =>
    let d := Vec2.dist hero (Located.pos a)
    if d < 22 then (rest, taken.push a) else (rest.push (if d < pull then Located.approach a hero 7 else a), taken)

def dropGems (fallen : @& Array Enemy.Fallen) (hero : Vec2) (gems : Array Gem) : Array Gem :=
  let gems := gems.filter fun g => Vec2.dist hero g.pos < 1200
  fallen.foldl (init := gems) fun gems d => if gems.size < 500 then gems.push { pos := d.pos, worth := d.was.worth } else gems

/-- 拾う -/
stage glean (s : @& Scene names) (toll : @& Toll names) : Gleaned :=
  let fallen := toll.foes.left
  let (gems, gained) := pick s.hero.pos 140 (dropGems fallen s.hero.pos s.props.gems)
  let (fruits, eaten) := pick s.hero.pos 60 s.props.fruits
  let (loots, taken) := pick s.hero.pos 80 (s.props.loots ++ fallen.filterMap fun d => d.cargo.map fun part => { pos := d.pos, part })
  let hurt := toll.hero.all fun h => h.health.now.val < s.hero.health.now.val
  let raw := gained.foldl (init := 0) fun n g => n + g.worth.val
  { gems, fruits, loots, found := taken.map (·.part)
    deeds := { xp := raw * (2 + s.arsenal.harvest), kills := fallen.size, fruits := eaten.size, hurt, still := s.still } }

/-- 育つ -/
stage flourish (s : @& Scene names) (gleaned : @& Gleaned) : Growth :=
  let (canopy, blooms) := s.canopy.grow gleaned.deeds
  { canopy, blooms }

def Shot.retarget (remap : @& Crowd.Remap old new) (s : Shot old) : Shot new :=
  { s with struck := s.struck.filterMap fun r => (remap.follow r).map (·.val) }

def toughness (clock stamina : Nat) : Pos :=
  let steps := clock / 600
  .add 1 (stamina * (100 + toughening.nat) ^ steps / 100 ^ steps - 1)

def around (hero : Vec2) (near far : Float) : Rand Vec2 :=
  return hero + Vec2.polar (← Rand.range near far) (← Rand.range 0 6.2832)

def randomFoe (clock : Nat) (hero : Vec2) : Rand Enemy.Alive := do
  let pos ← around hero 560 640
  let roll ← Rand.unit
  let body : Body := if roll < 0.06 && clock > 2700 then .brute else if roll < 0.35 && clock > 1200 then .swift else .grunt
  return .spawn pos body (toughness clock body.stamina)

def carrier (clock : Nat) (hero : Vec2) : Rand Enemy.Alive :=
  return .carry (← around hero 480 520) (← Part.draw) (toughness (clock / 2) 12)

def spawning (clock alive : Nat) : Nat :=
  if clock % (max 1 spawnEvery.nat) = 0 then min (maxFoes.nat - alive) (spawnCount.nat + clock / (max 1 swarmEvery.nat)) else 0

def comes (clock every first : Nat) : Bool := clock % (max 1 every) = first % (max 1 every)

def explode (a : Arsenal) (fallen : @& Array Enemy.Fallen) : Array Blast :=
  if a.burst = 0 then #[] else
    (fallen.extract 0 40).map fun d => { pos := d.pos, reach := min 150 (44 + 12 * a.burst.fastFloat), power := (a.might * a.burst + 1) / 2 }

/-- 入れ替わる -/
stage turnOver (s : @& Scene names) (toll : Toll names) (gleaned : @& Gleaned) (growth : @& Growth) : Rand Settled := do
  let fallen := toll.foes.left
  let born := spawning s.clock toll.foes.names.size
  let mut foes := toll.foes
  let mut next := s.nextName
  for _ in [0:born] do
    foes := foes.join next (← randomFoe s.clock s.hero.pos)
    next := next + 1
  if comes s.clock carrierEvery.nat 300 then
    foes := foes.join next (← carrier s.clock s.hero.pos)
    next := next + 1
  let fruits ← if growth.canopy.wants .fruit && comes s.clock fruitEvery.nat 240 then pure (gleaned.fruits.push { pos := ← around s.hero.pos 200 360 }) else pure gleaned.fruits
  let { names, kept, remap, .. } := foes
  return { battle := {
    clock := s.clock, hero := (toll.hero.getD s.hero).flourish growth.blooms, canopy := growth.canopy, names, foes := kept
    nextName := next, cooldown := s.cooldown, kills := s.kills + fallen.size, found := s.found ++ gleaned.found
    props := { shots := s.props.shots.map (·.retarget remap), gems := gleaned.gems, fruits, loots := gleaned.loots, blasts := explode s.arsenal fallen } } }
end Game
