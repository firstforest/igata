import Game.Stage
namespace Game
open Igata

def moveFoe (t : Tuning) (hero : Vec2) (g : @& Grid names) (r : Ref names) (e : Enemy.Alive) : Enemy.Alive :=
  let e := e.think hero
  let speed := e.slowed t.foeSpeed.val
  let to := (hero - e.pos).unit
  let v : Vec2 := match e.body with
    | .grunt => to * (0.9 * speed)
    | .swift => to * (1.6 * speed)
    | .brute (.approach _) => to * (0.7 * speed)
    | .brute (.windup w) => w.aim * (-0.3 : Float)
    | .brute (.dash d) => d.dir * (6.0 : Float)
    | .brute (.rest _) => .zero
    | .spitter (.prowl _) => to * ((if Vec2.dist hero e.pos > 240 then 1.0 else -0.5) * speed)
    | .spitter (.swell _) => .zero
    | .mender => to * ((if Vec2.dist hero e.pos > 260 then 1.0 else -0.6) * speed)
    | .bomb => to * (1.2 * speed)
  let shove := g.awayFromCrowd r e.pos 20
  e.moveTo (e.pos + v + e.carried + shove * t.push.val)

def moveShot (t : Tuning) (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (s : Shot names) : Option (Shot names) × Option (Ref names) :=
  match s.tick with
  | none => (none, none)
  | some s =>
    match s.aim with
    | .homing target =>
      let goal := (foes.get target).pos
      let dir := (s.dir + (goal - s.pos).unit * (0.35 : Float)).unit
      let pos := s.pos + dir * t.shotSpeed.val
      if Vec2.dist pos goal < 14 + t.shotSpeed.val / 2 then (none, some target) else (some { s.moveTo pos with dir }, none)
    | .stray =>
      let pos := s.pos + s.dir * t.shotSpeed.val
      match g.foldNear pos 16 none fun acc r _ => acc.or (some r) with
      | some r => (none, some r)
      | none => (some (s.moveTo pos), none)

def fireAtNearest (hero : Hero) (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) :=
  let count := 1 + hero.arsenal.more.val
  let near := g.foldNear hero.pos 380 (#[] : Array (Float × Ref names)) fun acc r q => acc.push (Vec2.dist2 hero.pos q, r)
  let near := if near.size > 400 then near.extract 0 400 else near
  let picks := (near.qsort fun a b => a.1 < b.1 || (a.1 == b.1 && a.2.index < b.2.index)).extract 0 count
  picks.foldl (init := shots) fun shots (_, r) =>
    let dir := ((foes.get r).pos - hero.pos).unit
    shots.push { pos := hero.pos, dir, left := 90, aim := .homing r, hit := hero.shotHit }

def Hero.steer (h : Hero) (t : Tuning) (dir : Vec2) : Hero :=
  { h.moveBy (dir * h.slowed t.heroSpeed.val + h.carried) with facing := if dir.len2 > 0 then dir else h.facing }

def moveShots (t : Tuning) (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) × Array (Target names × Hit) :=
  shots.foldl (init := (Array.emptyWithCapacity shots.size, #[])) fun (keep, landed) s =>
    let (s', struck) := moveShot t foes g s
    (match s' with | some s => keep.push s | none => keep, match struck with | some r => landed.push (.foe r, s.hit) | none => landed)

def moveGlobs (hero : Vec2) (globs : Array Glob) : Array Glob × Array (Target names × Hit) :=
  (Timed.advance globs).foldl (init := (#[], #[])) fun (keep, landed) g =>
    let g := g.moveBy (g.dir * (3.2 : Float))
    if Vec2.dist g.pos hero < 18 then (keep, landed.push (.hero, { power := 1, venom := 40 })) else (keep.push g, landed)

def throwSpear (hero : Hero) (clock : Nat) : Array (Spear names) :=
  if hero.arsenal.spear.val > 0 && clock % 80 = 0 then #[{ pos := hero.pos, dir := hero.facing, left := 60, struck := #[] }] else #[]

def moveSpears (power : Nat) (g : @& Grid names) (spears : Array (Spear names)) : Array (Spear names) × Array (Target names × Hit) :=
  (Timed.advance spears).foldl (init := (#[], #[])) fun (keep, landed) s =>
    let s := s.moveBy (s.dir * (11 : Float))
    let fresh := g.foldNear s.pos 24 #[] fun acc r _ => if s.struck.any (·.index == r.index) then acc else acc.push r
    (keep.push { s with struck := s.struck ++ fresh }, landed ++ fresh.map fun r => (.foe r, { power }))

def burnDown (fuses : Array Fuse) : Array Fuse × Array Vec2 :=
  fuses.foldl (init := (#[], #[])) fun (keep, bursts) f =>
    match f.tick with | some f => (keep.push f, bursts) | none => (keep, bursts.push f.pos)

def spew (foes : @& Crowd names Enemy.Alive) : Array Glob :=
  foes.items.filterMap fun e => e.spewing.map fun dir => { pos := e.pos, dir, left := 150 }

/-- 動く -/
def move (t : Tuning) (i : Input) : (b : Battle) → Scene b.names
  | { clock, hero, names, foes, props, nextName, cooldown, kills } =>
    let { shots, globs, pools, spears, fuses, glows, dying, gems, pops } := props
    let clock := clock + 1
    let hero := hero.steer t i.direction
    let near := Grid.build 20 foes
    let foes := foes.mapRef (moveFoe t hero.pos near)
    let before := shots.size
    let shots := if cooldown = 0 && names.size > 0 then fireAtNearest hero foes near shots else shots
    let fired := shots.size > before
    let (shots, struck) := moveShots t foes near shots
    let (globs, splashed) := moveGlobs hero.pos globs
    let (spears, pierced) := moveSpears (3 + 2 * hero.arsenal.spear.val) near (spears ++ throwSpear hero clock)
    let (fuses, bursts) := burnDown fuses
    { clock, hero, foes, near, landed := struck ++ splashed ++ pierced, bursts, fired, nextName, kills
      cooldown := if fired then t.fireEvery.nat * 8 / (8 + 2 * hero.arsenal.haste.val) else cooldown - 1
      props := {
        shots, globs := globs ++ spew foes, spears, fuses, gems
        pools := Timed.advance pools, glows := Timed.advance glows
        dying := dying.filterMap fun d => match d.fade with | .dying d => some d | .gone => none
        pops := (Timed.advance pops).map (·.moveBy ⟨0, -0.6⟩) } }
end Game
