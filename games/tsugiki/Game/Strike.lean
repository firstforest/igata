import Game.Stage
namespace Game
open Igata

def bladePosition (h : Hero) (count clock i : Nat) : Vec2 :=
  let ring := i / 8
  let inRing := min 8 (count - ring * 8)
  let spin := clock.fastFloat * (if ring % 2 = 0 then 0.07 else -0.05)
  h.pos + Vec2.polar (74 + 44 * ring.fastFloat) (spin + (i % 8).fastFloat * 6.2832 / inRing.fastFloat)

def nearestFrom (s : @& Scene names) (p : Vec2) (reach : Float) (struck : Array (Ref names)) : Option (Ref names) :=
  (s.foesBeforeMove.foldNear p reach (none : Option (Float × Ref names)) fun best r q =>
    let d := Vec2.dist2 p q
    if struck.contains r || best.any (fun b => b.1 < d || (b.1 == d && b.2.isBefore r)) then best else some (d, r)).map (·.2)

/-- 雷の通り道 -/
def Scene.thunderPath (s : @& Scene names) : Array (Ref names) :=
  if s.clock % 80 != 0 then #[] else
    (List.range (min 40 (3 * s.arsenal.thunder))).foldl (init := #[]) fun struck _ =>
      let (start, reach) : Vec2 × Float := match struck.back? with
        | some r => ((s.foes.get r).pos, 140)
        | none => (s.hero.pos, 300)
      match nearestFrom s start reach struck with
      | some r => struck.push r
      | none => struck

/-- 衝撃波の届く先 -/
def Scene.waveReach (s : @& Scene names) : Option Float :=
  if s.arsenal.wave > 0 && s.clock % 140 = 0 then some (min 360 (100 + 24 * s.arsenal.wave.fastFloat)) else none

/-- 体当たりの傷 -/
def Scene.bumpPower (s : @& Scene names) : Nat := 1 + s.clock / 5400

/-- 当てる -/
stage strike (scene : Scene names) : Blows names

/-- 着弾 -/
system landing in strike reads landed := do
  for (foe, power) in landed do
    hit foe { power }

/-- 回る刃 -/
system blades in strike reads clock, hero, arsenal, foesBeforeMove := do
  if clock % 8 = 0 then
    for k in [0:arsenal.blades] do
      for foe in foesBeforeMove.within 28 (bladePosition hero arsenal.blades clock k) do
        hit foe { power := (arsenal.might + 1) / 2 }

/-- 体当たり -/
system bump in strike reads hero, bumpPower, foes, foesBeforeMove := do
  let touching := foesBeforeMove.foldNear hero.pos 40 false fun found foe place =>
    found || Vec2.dist place hero.pos < (foes.get foe).body.radius + 9
  if touching then hit .hero { power := bumpPower }

/-- 雷 -/
system thunder in strike reads thunderPath, arsenal := do
  for foe in thunderPath do
    hit foe { power := 2 * arsenal.might }

/-- 衝撃波 -/
system wave in strike reads waveReach, arsenal, hero, foesBeforeMove := do
  if let some reach := waveReach then
    for foe in foesBeforeMove.within reach hero.pos do
      let away := (foesBeforeMove.pos foe - hero.pos).unit
      hit foe { power := arsenal.might * arsenal.wave, push := .of (away * (12 : Float)) }

/-- 爆発 -/
system bursts in strike reads bursting, foesBeforeMove := do
  for blast in bursting do
    for foe in foesBeforeMove.within blast.reach blast.pos do
      hit foe { power := blast.power }

assemble strike
end Game
