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

def bladePosition (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.float * 0.07 + i.float * 6.2832 / h.arsenal.blades.val.float)

def randomFoe (clock : Nat) (hero : Vec2) : Rand Enemy.Alive := do
  let pos := hero + Vec2.polar (← Rand.range 560 640) (← Rand.range 0 6.2832)
  let roll ← Rand.unit
  let wave := clock / 1200
  return if roll < 0.1 && clock > 900 then .spawn pos (.brute (.approach .start)) (Pos.add 14 (wave * 6))
  else if roll < 0.2 && clock > 600 then .spawn pos (.spitter (.prowl .hatch)) (Pos.add 6 (wave * 2))
  else if roll < 0.26 && clock > 700 then .spawn pos .mender (Pos.add 5 (wave * 2))
  else if roll < 0.36 && clock > 500 then .spawn pos .bomb (Pos.add 3 wave)
  else if roll < 0.55 && clock > 400 then .spawn pos .swift (Pos.add 2 wave)
  else .spawn pos .grunt (Pos.add 4 (wave * 2))

def gatherGems (hero : Vec2) (gems : Array Gem) : Array Gem × Nat :=
  gems.foldl (init := (Array.emptyWithCapacity gems.size, 0)) fun (keep, xp) g =>
    let d := Vec2.dist hero g.pos
    if d < 18 then (keep, xp + g.worth.val)
    else (keep.push (if d < 90 then Located.approach g hero 6 else g), xp)

def Hero.suffer (h : Hero) (hit : Hit) (clock : Nat) : Option Hero :=
  let felt := if h.guard.isSome then Hit.none else hit
  (withstand h felt clock).map fun h =>
    { h with guard := if felt.power > 0 then some 40 else h.guard.bind (·.pred?) }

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
  | { clock, hero, names, foes, shots, globs, pools, spears, fuses, glows, dying, gems, pops, nextName, cooldown, kills } =>
    let hero := hero.steer t i.direction
    let near := Grid.build 20 foes
    let foes := foes.mapRef (moveFoe t hero.pos near)
    let before := shots.size
    let shots := if cooldown = 0 && names.size > 0 then fireAtNearest hero foes near shots else shots
    let fired := shots.size > before
    let (shots, struck) := moveShots t foes near shots
    let (globs, splashed) := moveGlobs hero.pos globs
    let globs := globs ++ spew foes
    let (spears, pierced) := moveSpears (3 + 2 * hero.arsenal.spear.val) near (spears ++ throwSpear hero (clock + 1))
    let (fuses, bursts) := burnDown fuses
    { clock := clock + 1, hero, foes, near, shots, landed := struck ++ splashed ++ pierced, spears, fuses, bursts, fired, globs, gems, nextName, kills
      cooldown := if fired then t.fireEvery.nat * 8 / (8 + 2 * hero.arsenal.haste.val) else cooldown - 1
      pools := Timed.advance pools, glows := Timed.advance glows
      dying := dying.filterMap fun d => match d.fade with | .dying d => some d | .gone => none
      pops := (Timed.advance pops).map (·.moveBy ⟨0, -0.6⟩) }

def nearestFrom (s : @& Scene names) (p : Vec2) (reach : Float) (struck : Array (Ref names)) : Option (Ref names) :=
  (s.near.foldNear p reach (none : Option (Float × Ref names)) fun best r q =>
    let d := Vec2.dist2 p q
    if struck.any (·.index == r.index) || best.any (fun b => b.1 < d || (b.1 == d && b.2.index < r.index)) then best else some (d, r)).map (·.2)

def thunderPath (s : @& Scene names) : Array (Ref names) :=
  if s.clock % 90 != 0 then #[] else
    (List.range (3 * s.hero.arsenal.thunder.val)).foldl (init := #[]) fun struck _ =>
      let (start, reach) : Vec2 × Float := match struck.back? with
        | some r => ((s.foes.get r).pos, 130)
        | none => (s.hero.pos, 260)
      match nearestFrom s start reach struck with
      | some r => struck.push r
      | none => struck

def waveReach (s : @& Scene names) : Option Float :=
  let wave := s.hero.arsenal.wave.val
  if wave > 0 && s.clock % 150 = 0 then some (80 + 15 * wave.float) else none

def Enemy.Alive.mending (e : Enemy.Alive) (clock : Nat) : Bool :=
  match e.body with | .mender => clock % 60 = 0 && !e.frozen | _ => false

/-- 当てる物 -/
inductive Source
  /-- 着弾 -/
  | landing
  /-- 回る刃 -/
  | blades
  /-- 体当たり -/
  | bump
  /-- 雷 -/
  | thunder
  /-- 毒の沼 -/
  | pools
  /-- 衝撃波 -/
  | wave
  /-- 爆発 -/
  | bursts
  /-- 手当て -/
  | mending

instance : Listed Source where
  all := #[.landing, .blades, .bump, .thunder, .pools, .wave, .bursts, .mending]
  complete a := by cases a <;> simp

def Source.attack : Source → Attack names
  | .landing => fun s ledger => s.landed.foldl (fun l (target, hit) => l.hit target hit) ledger
  | .blades => fun s ledger =>
    if s.clock % 8 != 0 then ledger else
      (List.range s.hero.arsenal.blades.val).foldl (init := ledger) fun ledger k =>
        s.near.foldNear (bladePosition s.hero s.clock k) 26 ledger fun l r _ => l.hit (.foe r) { power := 2 + s.hero.arsenal.power.val }
  | .bump => fun s ledger =>
    if s.near.foldNear s.hero.pos 20 false fun _ _ _ => true then ledger.hit .hero { power := 1 } else ledger
  | .thunder => fun s ledger =>
    (thunderPath s).foldl (fun l r => l.hit (.foe r) { power := 5 + s.hero.arsenal.power.val }) ledger
  | .pools => fun s ledger =>
    s.pools.foldl (init := ledger) fun ledger pool =>
      s.everyoneNear pool.pos poolRadius ledger fun l target _ => l.hit target { venom := 20 }
  | .wave => fun s ledger =>
    match waveReach s with
    | none => ledger
    | some reach => s.near.foldNear s.hero.pos reach ledger fun l r q => l.hit (.foe r) { power := 1, push := .of ((q - s.hero.pos).unit * (14 : Float)) }
  | .bursts => fun s ledger =>
    s.bursts.foldl (init := ledger) fun ledger p =>
      s.everyoneNear p burstRadius ledger fun l target q => l.hit target { power := 3, fire := 30, push := .of ((q - p).unit * (8 : Float)) }
  | .mending => fun s ledger =>
    s.foes.foldRef ledger fun ledger self e =>
      if e.mending s.clock then
        s.near.foldNear e.pos mendRadius ledger fun l r _ => if r.index = self.index then l else l.hit (.foe r) { mend := 3 }
      else ledger

/-- 当てる -/
def strike (s : @& Scene names) : Blows names := .gather s Source.attack

def popHits (room : Nat) (foes : @& Crowd names Enemy.Alive) (hits : @& Crowd names Hit) : Array Pop :=
  (Array.range names.size).foldl (init := #[]) fun pops k =>
    match Crowd.ref? names k with
    | some r => let h := hits.get r
      if h.power > 0 && pops.size < room then pops.push { pos := (foes.get r).pos + ⟨0, -14⟩, amount := h.power, left := 28 } else pops
    | none => pops

/-- 受ける -/
def suffer (s : @& Scene names) (blows : @& Blows names) : Toll names where
  foes := s.foes.sift fun r e => match e.suffer (blows.foes.get r) s.clock with
    | .alive e => .stay e
    | .dying d => .leave d
  hero := s.hero.suffer blows.hero s.clock
  pops := popHits (80 - s.pops.size) s.foes blows.foes

def dropGems (fallen : @& Array Enemy.Dying) (gems : Array Gem) : Array Gem :=
  fallen.foldl (init := gems) fun gems d =>
    if gems.size < 600 then gems.push { pos := d.pos, worth := match d.was with | .brute _ => 5 | .spitter _ | .mender => 2 | _ => 1 } else gems

def Shot.retarget (remap : @& Crowd.Remap old new) (s : Shot old) : Shot new :=
  { s with aim := match s.aim with
    | .homing r => match remap.follow r with | some r => .homing r.val | none => .stray
    | .stray => .stray }

def Spear.retarget (remap : @& Crowd.Remap old new) (s : Spear old) : Spear new :=
  { s with struck := s.struck.filterMap fun r => (remap.follow r).map (·.val) }

def spawnCount (t : Tuning) (clock alive : Nat) : Nat :=
  if clock % (max 1 t.spawnEvery.nat) = 0 then min (t.maxFoes.nat - alive) (t.spawnCount.nat + clock / 1800) else 0

def spill (fallen : @& Array Enemy.Dying) : Array Pool :=
  fallen.filterMap fun d => match d.was with | .spitter _ => some { pos := d.pos, left := 300 } | _ => none

def light (fallen : @& Array Enemy.Dying) : Array Fuse :=
  fallen.filterMap fun d => match d.was with | .bomb => some { pos := d.pos, left := 8 } | _ => none

def glowsOf (s : @& Scene names) : Array Afterglow :=
  let path := (thunderPath s).map fun r => (s.foes.get r).pos
  let bolts := if path.isEmpty then #[] else #[Glow.bolt (#[s.hero.pos] ++ path)]
  let waves := (waveReach s).toArray.map (Glow.wave s.hero.pos)
  let mends := s.foes.foldRef #[] fun out _ e => if e.mending s.clock then out.push (Glow.mend e.pos) else out
  (bolts ++ waves ++ s.bursts.map Glow.burst ++ mends).map ({ glow := ·, left := 14 })

/-- 入れ替わる -/
def turnOver (t : Tuning) (s : @& Scene names) (toll : Toll names) : Rand Battle := do
  let fallen := toll.foes.left
  let born := spawnCount t s.clock toll.foes.names.size
  let mut foes := toll.foes
  for k in [0:born] do foes := foes.join (s.nextName + k) (← randomFoe s.clock s.hero.pos)
  let (gems, gained) := gatherGems s.hero.pos (dropGems fallen s.gems)
  let hero := toll.hero.getD s.hero
  let { names, kept, remap, .. } := foes
  return {
    clock := s.clock, hero := { hero with xp := hero.xp + gained }, names, foes := kept
    shots := s.shots.map (·.retarget remap)
    globs := s.globs, pools := s.pools ++ spill fallen, glows := s.glows ++ glowsOf s
    spears := s.spears.map (·.retarget remap), fuses := s.fuses ++ light fallen, dying := s.dying ++ fallen, gems, pops := s.pops ++ toll.pops
    nextName := s.nextName + born, cooldown := s.cooldown, kills := s.kills + fallen.size }

/-- 決まる -/
def judge (toll : @& Toll names) (b : Battle) : Rand Outcome := do
  if toll.hero.isNone then return .dead b
  if b.hero.xp < b.hero.xpToNext then return .ongoing b
  let hero := { b.hero with xp := b.hero.xp - b.hero.xpToNext, level := b.hero.level.add 1 }
  return .levelUp { b with hero } (← Offers.draw)

def cuesOf (s : @& Scene names) (toll : @& Toll names) (gained : Bool) (o : @& Outcome) : Array Cue :=
  let hurt := toll.hero.any fun h => h.health.now.val < s.hero.health.now.val
  let when (b : Bool) (c : Cue) : Array Cue := if b then #[c] else #[]
  when s.fired .shoot ++ when (s.globs.any (·.left.val == 150)) .spit ++ when ((thunderPath s).size > 0) .thunder ++ when (waveReach s).isSome .wave ++ when (s.bursts.size > 0) .burst ++ when (toll.pops.size > 0) .hit ++ when (toll.foes.left.size > 0) .kill ++ when gained .pickup ++ when hurt .hurt
    ++ match o with | .ongoing _ => #[] | .levelUp .. => #[.levelUp] | .dead _ => #[.dead]

/-- 1ステップ -/
def stepBattle (t : Tuning) (b : Battle) (i : Input) : Rand (Outcome × Array Cue) := do
  let scene := move t i b
  let blows := strike scene
  let toll := suffer scene blows
  let next ← turnOver t scene toll
  let gained := next.hero.xp > scene.hero.xp
  let outcome ← judge toll next
  return (outcome, cuesOf scene toll gained outcome)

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
