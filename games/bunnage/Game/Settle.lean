import Game.Hand
import Game.Strike
namespace Game
open Igata

variable [Tuning]

def Hero.suffer (h : Hero) (hit : Hit) : Option Hero :=
  let felt := if h.guard.isSome then Hit.none else hit
  (withstand h felt).map fun h => { h with guard := if felt.power > 0 then some 75 else h.guard.bind (·.pred?) }

def Body.suffer (body : Body names) (hit : Hit) : Body names :=
  match body with
  | .prowling p => (p.suffer hit).any
  | .lying l => if l.thing = .barrel && hit.power > 0 then .broken l.shatter else .lying l
  | body => body

def Battle.unseen (b : Battle) (p : Vec2) : Bool := !b.camera.sees p 60

def Battle.leavesBehind (b : Battle) (p : Vec2) : Bool :=
  b.unseen p && (Vec2.dist b.hero.pos p > b.hero.level.outskirts + 500 || regionAt p ≠ regionAt b.hero.pos)

/-- 受ける -/
stage suffer (b : @& Battle) (s : @& Scene b.names) (blows : @& Blows b.names) : Toll b.names where
  bodies := s.bodies.sift fun r body => match body.suffer (blows.bodies.get r) with
    | .broken b => .leave (.wrecked b.wreck)
    | .prowling p => if p.origin.isHorde && b.leavesBehind p.pos then .leave .strayed else .stay (.prowling p)
    | body => .stay body
  hero := s.hero.suffer blows.hero
  blows := s.bodies.foldRef (init := #[]) fun all r body => match body with
    | .prowling p => let h := blows.bodies.get r; if h.power > 0 then all.push { name := r.name, pos := p.pos, power := h.power } else all
    | _ => all

def Wreck.worth (w : Wreck) : Nat := match w.kind with | .foe s => s.worth | .thing _ => 0

def reliefAt (before now : Nat) : Nat := now / 10 - before / 10

def Hero.learn (h : Hero) (gained : Nat) : Hero × Array Level :=
  go topLevel { h with xp := h.xp + gained } #[]
where
  go : Nat → Hero → Array Level → Hero × Array Level
    | 0, h, grown => (h, grown)
    | n + 1, h, grown => match h.level.next? with
      | some level => if h.xp ≥ h.level.toNext then go n (h.grown level) (grown.push level) else (h, grown)
      | none => (h, grown)

def Hero.rewarded (h : Hero) (wrecks : Array Wreck) (relief : Nat) : Hero × Array Level :=
  let rested := { h with health := h.health.healed relief }
  rested.learn (learning.nat * (wrecks.foldl (· + ·.worth) 0))

def Wreck.sprout (w : Wreck) : Option Sprout := do
  let id ← w.origin.seed?
  return { id, left := ← id.regrowth }

def Wreck.explosion (w : Wreck) : Option Blast :=
  match w.kind with | .thing .barrel => some { pos := w.pos, reach := 95, power := 16 } | _ => none

def Wreck.rubble (terrain : @& Terrain) (w : Wreck) : Array Plant :=
  match w.kind with
  | .thing .hut | .thing .wall => #[0, 1, 2].map fun (k : Nat) => { kind := .thing .rock, pos := terrain.stayingOut 18 w.pos (w.pos + Vec2.polar 30 (k.fastFloat * 2.0944)) }
  | _ => #[]

def growsUnseen (ground : @& Ground names) (hero : Vec2) (p : Plant) : Bool :=
  let away : Float := match p.kind with | .foe _ => 620 | .thing _ => 90
  Vec2.dist hero p.pos > away && (ground.around (p.kind.radius + 4) p.pos).isEmpty

/-- 押し寄せて来た敵 -/
structure Surge where
  /-- 現れる敵 -/
  plants : Array Plant

def crowding (level : Level) (toppled : Nat) (region : Region) : Nat :=
  let most := min (horde.nat * (30 + toppled) / 720) (horde.nat * level.throngShare / 100)
  min horde.nat (max 1 (if region = .nest then most / 2 else most))

def Battle.burrows (b : Battle) (region : Region) : Array Vec2 :=
  let all := region.spots.map land.tiles.center
  let hidden := all.filter fun p => b.unseen p && Vec2.dist p b.hero.pos < b.hero.level.outskirts + 400
  if !hidden.isEmpty then hidden else all.filter fun p => !b.unseen p && Vec2.dist p b.hero.pos > 260

/-- 押し寄せる -/
stage surge (b : @& Battle) (s : @& Scene b.names) (toll : @& Toll b.names) : Surge :=
  let region := regionAt s.hero.pos
  let hordeAt := toll.bodies.kept.filterMap fun | .prowling p => if p.origin.isHorde then some (regionAt p.pos) else none | _ => none
  let room := min (horde.nat - hordeAt.size) (crowding s.hero.level b.toppled region - hordeAt.count region)
  if b.tide matches .still || b.clock % 8 ≠ 0 || room = 0 then { plants := #[] } else
    let burrows := b.burrows region
    let burrow := burrows[b.clock / 8 * 977 % burrows.size]?
    { plants := burrow.toArray.flatMap fun center => (Array.range (min 8 room)).filterMap fun k =>
        let species := region.throng (b.nextName + k)
        let spot := center + Vec2.polar (26 * k.fastFloat.sqrt) (k.fastFloat * 2.4)
        let pos := b.terrain.stayingOut species.radius spot spot
        if (b.unseen pos == b.unseen center) && !b.terrain.isCliffAt pos && regionAt pos = region then some { pos, kind := .foe species, origin := .horde } else none }

/-- 入れ替わる -/
stage turnOver (b : @& Battle) (h : @& Handled b.names) (s : @& Scene b.names) (toll : Toll b.names) (surge : Surge) : Settled :=
  let wrecks := toll.wrecks
  let toppled := b.toppled + fallenFoes wrecks
  let (hero, grown) := (toll.hero.map (·.rewarded wrecks (reliefAt b.toppled toppled))).getD (s.hero, #[])
  let (sprouts, grownPlants) := b.sprouts.foldl (init := (#[], #[])) fun (waiting, ready) sprout =>
    match sprout.tick with
    | some sprout => (waiting.push sprout, ready)
    | none => if growsUnseen s.ground hero.pos sprout.id.plant then (waiting, ready.push sprout.id.plant) else (waiting.push sprout, ready)
  let plants := grownPlants ++ wrecks.flatMap (·.rubble b.terrain) ++ surge.plants
  let bodies := plants.zipIdx.foldl (init := toll.bodies) fun all (p, k) => all.join (b.nextName + k) p.body
  let bodies := match h.uproot with
    | some u => bodies.join (b.nextName + plants.size) (.held (.uproot u.trigger u.grip u.light))
    | none => bodies
  { grown, battle := {
      clock := b.clock + 1, hero, names := bodies.names, bodies := bodies.kept.map (·.follow bodies.remap)
      sprouts := sprouts ++ wrecks.filterMap (·.sprout), blasts := s.coming ++ wrecks.filterMap (·.explosion), terrain := (h.uproot.map fun u => b.terrain.uprooted u.wall).getD b.terrain, eye := hero.chasedBy b.eye, aiming := h.aiming, awaiting := h.awaiting, tide := b.tide, toppled, nextName := b.nextName + plants.size + h.uproot.toArray.size } }
end Game
