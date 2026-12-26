import Game.World
/-! 1ステップの進め方。状態と入力から、次の状態と合図を返すだけの純粋な計算。 -/
namespace Game
open Igata

/-- 敵を1体進める。`g` は動く前の位置の索引。 -/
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
  let shove := g.crowding r e.pos 20
  e.moveTo (e.pos + v + shove * t.push.val)

/-- 弾を1つ進める。当たれば相手と、消えるかどうかを返す。 -/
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

/-- 近い敵から順に、別々の敵へ撃つ。 -/
def fire (hero : Hero) (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) :=
  let count := 1 + hero.arsenal.more.val
  let near := g.foldNear hero.pos 380 (#[] : Array (Float × Ref names)) fun acc r q => acc.push (Vec2.dist2 hero.pos q, r)
  let near := if near.size > 400 then near.extract 0 400 else near
  let picks := (near.qsort fun a b => a.1 < b.1 || (a.1 == b.1 && a.2.index < b.2.index)).extract 0 count
  picks.foldl (init := shots) fun shots (_, r) =>
    let dir := ((foes.get r).pos - hero.pos).unit
    shots.push { pos := hero.pos, dir, left := 90, aim := .homing r, hit := hero.shotHit }

/-- 回る刃の位置 -/
def bladeAt (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.float * 0.07 + i.float * 6.2832 / h.arsenal.blades.val.float)

/-- 湧く敵を決める。時間がたつほど硬く、種類が増える。 -/
def newcomer (clock : Nat) (hero : Vec2) : Rand Enemy.Alive := do
  let pos := hero + Vec2.polar (← Rand.range 560 640) (← Rand.range 0 6.2832)
  let roll ← Rand.unit
  let wave := clock / 1200
  return if roll < 0.1 && clock > 900 then .spawn pos (.brute (.approach .start)) (Pos.add 14 (wave * 6))
  else if roll < 0.35 && clock > 400 then .spawn pos .swift (Pos.add 2 wave)
  else .spawn pos .grunt (Pos.add 4 (wave * 2))

/-- 石を引き寄せて拾う。 -/
def gather (hero : Vec2) (gems : Array Gem) : Array Gem × Nat :=
  gems.foldl (init := (Array.emptyWithCapacity gems.size, 0)) fun (keep, xp) g =>
    let d := Vec2.dist hero g.pos
    if d < 18 then (keep, xp + g.worth.val)
    else (keep.push (if d < 90 then Located.approach g hero 6 else g), xp)

/-- 主人公が敵に触れたか。無敵の間は傷つかない。`none` は力尽きた。 -/
def Hero.touch (h : Hero) (touching : Bool) : Option (Hero × Bool) :=
  match h.guard with
  | some g => some ({ h with guard := g.pred? }, false)
  | none =>
    if touching then
      match h.health.hurt 1 with
      | some health => some ({ h with health, guard := some 40 }, true)
      | none => none
    else some (h, false)

def fight (t : Tuning) (b : Battle) (i : Input) : Rand (Outcome × Array Cue) := do
  let { clock, hero, names, foes, shots, dying, gems, pops, nextName, cooldown, kills } := b
  let clock := clock + 1
  let mut cues : Array Cue := #[]
  -- 主人公
  let dir := i.direction
  let hero := { hero.moveBy (dir * t.heroSpeed.val) with facing := if dir.len2 > 0 then dir else hero.facing }
  -- 敵
  let g := Grid.build 20 foes
  let foes := foes.mapRef (moveFoe t hero.pos g)
  -- 撃つ
  let ready := cooldown = 0 && names.size > 0
  let before := shots.size
  let shots := if ready then fire hero foes g shots else shots
  let fired := shots.size > before
  let cooldown := if fired then t.fireEvery.nat * 8 / (8 + 2 * hero.arsenal.haste.val) else cooldown - 1
  if fired then cues := cues.push .shoot
  -- 当たり
  let (shots, hits) := shots.foldl (init := (Array.emptyWithCapacity shots.size, Crowd.fill names Hit.none)) fun (keep, hits) s =>
    let (s', struck) := moveShot t foes g s
    let hits := match struck with
      | some r => hits.modify r (·.join s.hit)
      | none => hits
    (match s' with | some s => keep.push s | none => keep, hits)
  let hits := if clock % 8 != 0 then hits else
    (List.range hero.arsenal.blades.val).foldl (init := hits) fun hits k =>
      g.foldNear (bladeAt hero clock k) 26 hits fun hits r _ => hits.modify r (·.join ⟨2 + hero.arsenal.power.val, false, false⟩)
  let pops := (Timed.advance pops).map (·.moveBy ⟨0, -0.6⟩)
  let pops := (Array.range names.size).foldl (init := pops) fun pops k =>
    match Crowd.ref? names k with
    | some r => let h := hits.get r
      if h.power > 0 && pops.size < 80 then pops.push { pos := (foes.get r).pos + ⟨0, -14⟩, amount := h.power, left := 28 } else pops
    | none => pops
  if pops.any (·.left.val == 28) then cues := cues.push .hit
  -- 生き残りと、倒れる者に分ける
  let sifted := foes.sift fun r e => match e.suffer (hits.get r) clock with
    | .alive e => .stay e
    | .dying d => .leave d
  let fallen := sifted.left
  if fallen.size > 0 then cues := cues.push .kill
  let gems := fallen.foldl (init := gems) fun gems d =>
    if gems.size < 600 then gems.push { pos := d.pos, worth := if d.big then 5 else 1 } else gems
  let dying := dying.filterMap fun d => match d.fade with | .dying d => some d | .gone => none
  let dying := dying ++ fallen
  -- 湧く
  let room := t.maxFoes.nat - sifted.names.size
  let born := if clock % (max 1 t.spawnEvery.nat) = 0 then min room (t.spawnCount.nat + clock / 1800) else 0
  let mut sifted := sifted
  for k in [0:born] do
    let e ← newcomer clock hero.pos
    sifted := sifted.join (nextName + k) e
  -- 弾の狙いを、新しい名簿へ付け替える。相手がもういなければ、まっすぐ飛び続ける
  let { names, kept := foes, remap, .. } := sifted
  let shots := shots.map fun s => { s with aim := match s.aim with
    | .homing r => match remap.follow r with | some r => .homing r.val | none => .stray
    | .stray => .stray : Shot names }
  -- 石と経験値
  let (gems, gained) := gather hero.pos gems
  if gained > 0 then cues := cues.push .pickup
  let hero := { hero with xp := hero.xp + gained }
  -- 触れたか
  let touching := g.foldNear hero.pos 20 false fun _ _ _ => true
  let battle (hero : Hero) : Battle :=
    { clock, hero, names, foes, shots, dying, gems, pops, nextName := nextName + born, cooldown, kills := kills + fallen.size }
  match hero.touch touching with
  | none => return (.dead (battle hero), cues.push .dead)
  | some (hero, hurt) =>
    if hurt then cues := cues.push .hurt
    if hero.xp ≥ hero.need then
      let hero := { hero with xp := hero.xp - hero.need, level := hero.level.add 1 }
      return (.levelUp (battle hero) (← Offers.draw), cues.push .levelUp)
    return (.ongoing (battle hero), cues)

def play (t : Tuning) (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  let go := i.pressed .confirm || i.pressed .fire
  match p with
  | .title s => return if go then (.playing s.begin, #[.start]) else (.title s, #[])
  | .playing s =>
    let (o, cues) ← fight t s.battle i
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
  let ((phase, cues), rng) := play t phase i rng
  ({ rng, phase }, cues)
end Game
