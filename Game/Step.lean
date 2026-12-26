import Game.World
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
  let shove := g.awayFromCrowd r e.pos 20
  e.moveTo (e.pos + v + shove * t.push.val)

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

def bladePosition (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.float * 0.07 + i.float * 6.2832 / h.arsenal.blades.val.float)

def randomFoe (clock : Nat) (hero : Vec2) : Rand Enemy.Alive := do
  let pos := hero + Vec2.polar (← Rand.range 560 640) (← Rand.range 0 6.2832)
  let roll ← Rand.unit
  let wave := clock / 1200
  return if roll < 0.1 && clock > 900 then .spawn pos (.brute (.approach .start)) (Pos.add 14 (wave * 6))
  else if roll < 0.35 && clock > 400 then .spawn pos .swift (Pos.add 2 wave)
  else .spawn pos .grunt (Pos.add 4 (wave * 2))

def gatherGems (hero : Vec2) (gems : Array Gem) : Array Gem × Nat :=
  gems.foldl (init := (Array.emptyWithCapacity gems.size, 0)) fun (keep, xp) g =>
    let d := Vec2.dist hero g.pos
    if d < 18 then (keep, xp + g.worth.val)
    else (keep.push (if d < 90 then Located.approach g hero 6 else g), xp)

def Hero.touch (h : Hero) (touching : Bool) : Option (Hero × Bool) :=
  match h.guard with
  | some g => some ({ h with guard := g.pred? }, false)
  | none =>
    if touching then
      match h.health.hurt 1 with
      | some health => some ({ h with health, guard := some 40 }, true)
      | none => none
    else some (h, false)

def Hero.steer (h : Hero) (t : Tuning) (dir : Vec2) : Hero :=
  { h.moveBy (dir * t.heroSpeed.val) with facing := if dir.len2 > 0 then dir else h.facing }

def moveShots (t : Tuning) (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) × Crowd names Hit :=
  shots.foldl (init := (Array.emptyWithCapacity shots.size, Crowd.fill names Hit.none)) fun (keep, hits) s =>
    let (s', struck) := moveShot t foes g s
    let hits := match struck with
      | some r => hits.modify r (·.join s.hit)
      | none => hits
    (match s' with | some s => keep.push s | none => keep, hits)

def addBladeHits (hero : Hero) (clock : Nat) (g : @& Grid names) (hits : Crowd names Hit) : Crowd names Hit :=
  if clock % 8 != 0 then hits else
    (List.range hero.arsenal.blades.val).foldl (init := hits) fun hits k =>
      g.foldNear (bladePosition hero clock k) 26 hits fun hits r _ => hits.modify r (·.join ⟨2 + hero.arsenal.power.val, false, false⟩)

def newPopLife : Pos := 28

def popHits (foes : @& Crowd names Enemy.Alive) (hits : @& Crowd names Hit) (pops : Array Pop) : Array Pop :=
  (Array.range names.size).foldl (init := pops) fun pops k =>
    match Crowd.ref? names k with
    | some r => let h := hits.get r
      if h.power > 0 && pops.size < 80 then pops.push { pos := (foes.get r).pos + ⟨0, -14⟩, amount := h.power, left := newPopLife } else pops
    | none => pops

def dropGems (fallen : @& Array Enemy.Dying) (gems : Array Gem) : Array Gem :=
  fallen.foldl (init := gems) fun gems d =>
    if gems.size < 600 then gems.push { pos := d.pos, worth := if d.big then 5 else 1 } else gems

def Shot.retarget (remap : @& Crowd.Remap old new) (s : Shot old) : Shot new :=
  { s with aim := match s.aim with
    | .homing r => match remap.follow r with | some r => .homing r.val | none => .stray
    | .stray => .stray }

def spawnCount (t : Tuning) (clock alive : Nat) : Nat :=
  if clock % (max 1 t.spawnEvery.nat) = 0 then min (t.maxFoes.nat - alive) (t.spawnCount.nat + clock / 1800) else 0

def stepBattle (t : Tuning) (b : Battle) (i : Input) : Rand (Outcome × Array Cue) := do
  let { clock, hero, names, foes, shots, dying, gems, pops, nextName, cooldown, kills } := b
  let clock := clock + 1
  let mut cues : Array Cue := #[]
  let hero := hero.steer t i.direction
  let g := Grid.build 20 foes
  let foes := foes.mapRef (moveFoe t hero.pos g)

  let ready := cooldown = 0 && names.size > 0
  let before := shots.size
  let shots := if ready then fireAtNearest hero foes g shots else shots
  let fired := shots.size > before
  let cooldown := if fired then t.fireEvery.nat * 8 / (8 + 2 * hero.arsenal.haste.val) else cooldown - 1
  if fired then cues := cues.push .shoot

  let (shots, hits) := moveShots t foes g shots
  let hits := addBladeHits hero clock g hits
  let pops := popHits foes hits ((Timed.advance pops).map (·.moveBy ⟨0, -0.6⟩))
  if pops.any (·.left == newPopLife) then cues := cues.push .hit

  let sifted := foes.sift fun r e => match e.suffer (hits.get r) clock with
    | .alive e => .stay e
    | .dying d => .leave d
  let fallen := sifted.left
  if fallen.size > 0 then cues := cues.push .kill
  let gems := dropGems fallen gems
  let dying := dying.filterMap fun d => match d.fade with | .dying d => some d | .gone => none
  let dying := dying ++ fallen

  let born := spawnCount t clock sifted.names.size
  let mut sifted := sifted
  for k in [0:born] do
    let e ← randomFoe clock hero.pos
    sifted := sifted.join (nextName + k) e
  let { names, kept := foes, remap, .. } := sifted
  let shots := shots.map (·.retarget remap)

  let (gems, gained) := gatherGems hero.pos gems
  if gained > 0 then cues := cues.push .pickup
  let hero := { hero with xp := hero.xp + gained }
  let touching := g.foldNear hero.pos 20 false fun _ _ _ => true
  let battle (hero : Hero) : Battle :=
    { clock, hero, names, foes, shots, dying, gems, pops, nextName := nextName + born, cooldown, kills := kills + fallen.size }
  match hero.touch touching with
  | none => return (.dead (battle hero), cues.push .dead)
  | some (hero, hurt) =>
    if hurt then cues := cues.push .hurt
    if hero.xp ≥ hero.xpToNext then
      let hero := { hero with xp := hero.xp - hero.xpToNext, level := hero.level.add 1 }
      return (.levelUp (battle hero) (← Offers.draw), cues.push .levelUp)
    return (.ongoing (battle hero), cues)

def stepPhase (t : Tuning) (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  let go := i.pressed .confirm || i.pressed .fire
  match p with
  | .title s => return if go then (.playing s.begin, #[.start]) else (.title s, #[])
  | .playing s =>
    let (o, cues) ← stepBattle t s.battle i
    return ((s.advance o).any, cues)
  | .choosing s =>
    let pick : Option (Offers → Upgrade) :=
      if i.pressed .one then some (·.a) else if i.pressed .two then some (·.b) else if i.pressed .three then some (·.c)
      else if i.pressed .fire && i.pointer.y > 200 && i.pointer.y < 360 then
        some (if i.pointer.x < 360 then (·.a) else if i.pointer.x < 600 then (·.b) else (·.c))
      else none
    match pick with
    | some f => return (.playing (s.choose f), #[.choose])
    | none => return (.choosing s, #[])
  | .over s => return if go then (.title s.retry, #[]) else (.over s, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot }

@[export game_step] def step (t : Tuning) (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase } := w
  let ((phase, cues), rng) := stepPhase t phase i rng
  ({ rng, phase }, cues)
end Game
