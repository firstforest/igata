import Game.Strike
namespace Game
open Igata

def Hero.suffer (h : Hero) (hit : Hit) (clock : Nat) : Option Hero :=
  let felt := if h.guard.isSome then Hit.none else hit
  (withstand h felt clock).map fun h =>
    { h with guard := if felt.power > 0 then some 40 else h.guard.bind (·.pred?) }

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
  pops := popHits (80 - s.props.pops.size) s.foes blows.foes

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

def dropGems (fallen : @& Array Enemy.Dying) (gems : Array Gem) : Array Gem :=
  fallen.foldl (init := gems) fun gems d =>
    if gems.size < 600 then gems.push { pos := d.pos, worth := match d.was with | .brute _ => 5 | .spitter _ | .mender => 2 | _ => 1 } else gems

def Shot.retarget (remap : @& Crowd.Remap old new) (s : Shot old) : Shot new :=
  { s with aim := match s.aim with
    | .homing r => match remap.follow r with | some r => .homing r.val | none => .stray
    | .stray => .stray }

def Spear.retarget (remap : @& Crowd.Remap old new) (s : Spear old) : Spear new :=
  { s with struck := s.struck.filterMap fun r => (remap.follow r).map (·.val) }

def Props.retarget (remap : @& Crowd.Remap old new) (p : Props old) : Props new :=
  { p with shots := p.shots.map (·.retarget remap), spears := p.spears.map (·.retarget remap) }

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
  let (gems, gained) := gatherGems s.hero.pos (dropGems fallen s.props.gems)
  let hero := toll.hero.getD s.hero
  let { names, kept, remap, .. } := foes
  let props := s.props.retarget remap
  return {
    clock := s.clock, hero := { hero with xp := hero.xp + gained }, names, foes := kept
    nextName := s.nextName + born, cooldown := s.cooldown, kills := s.kills + fallen.size
    props := { props with
      gems, pools := props.pools ++ spill fallen, fuses := props.fuses ++ light fallen, glows := props.glows ++ glowsOf s
      dying := props.dying ++ fallen, pops := props.pops ++ toll.pops } }
end Game
