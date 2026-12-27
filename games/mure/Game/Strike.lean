import Game.Stage
namespace Game
open Igata

def bladePosition (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.fastFloat * 0.07 + i.fastFloat * 6.2832 / h.arsenal.blades.val.fastFloat)

def nearestFrom (s : @& Scene names) (p : Vec2) (reach : Float) (struck : Array (Ref names)) : Option (Ref names) :=
  (s.foesBeforeMove.foldNear p reach (none : Option (Float × Ref names)) fun best r q =>
    let d := Vec2.dist2 p q
    if struck.contains r || best.any (fun b => b.1 < d || (b.1 == d && b.2.isBefore r)) then best else some (d, r)).map (·.2)

/-- 雷の通り道 -/
def Scene.thunderPath (s : @& Scene names) : Array (Ref names) :=
  if s.clock % 90 != 0 then #[] else
    (List.range (3 * s.hero.arsenal.thunder.val)).foldl (init := #[]) fun struck _ =>
      let (start, reach) : Vec2 × Float := match struck.back? with
        | some r => ((s.foes.get r).pos, 130)
        | none => (s.hero.pos, 260)
      match nearestFrom s start reach struck with
      | some r => struck.push r
      | none => struck

/-- 衝撃波の届く先 -/
def Scene.waveReach (s : @& Scene names) : Option Float :=
  let wave := s.hero.arsenal.wave.val
  if wave > 0 && s.clock % 150 = 0 then some (80 + 15 * wave.fastFloat) else none

def Enemy.Alive.mending (e : Enemy.Alive) (clock : Nat) : Bool :=
  match e.body with | .mender => clock % 60 = 0 && !e.frozen | _ => false

/-- 当てる -/
stage strike (scene : Scene names) : Blows names

/-- 着弾 -/
system landing in strike reads landed := do
  for (target, blow) in landed do
    hit target blow

/-- 回る刃 -/
system blades in strike reads clock, hero, foesBeforeMove := do
  if clock % 8 = 0 then
    for k in [0:hero.arsenal.blades.val] do
      for foe in foesBeforeMove.within 26 (bladePosition hero clock k) do
        hit foe { power := 2 + hero.arsenal.power.val }

/-- 体当たり -/
system bump in strike reads hero, foesBeforeMove := do
  unless (foesBeforeMove.within 20 hero.pos).isEmpty do
    hit .hero { power := 1 }

/-- 雷 -/
system thunder in strike reads thunderPath, hero := do
  for foe in thunderPath do
    hit foe { power := 5 + hero.arsenal.power.val }

/-- 毒の沼 -/
system pools in strike reads props.pools, everyone := do
  for pool in pools do
    for target in everyone.within poolRadius pool.pos do
      hit target { venom := 20 }

/-- 衝撃波 -/
system wave in strike reads waveReach, hero, foesBeforeMove := do
  if let some reach := waveReach then
    for foe in foesBeforeMove.within reach hero.pos do
      let away := (foesBeforeMove.pos foe - hero.pos).unit
      hit foe { power := 1, push := .of (away * (14 : Float)) }

/-- 爆発 -/
system bursts in strike reads bursts, everyone := do
  for center in bursts do
    for target in everyone.within burstRadius center do
      let away := (everyone.pos target - center).unit
      hit target { power := 3, fire := 30, push := .of (away * (8 : Float)) }

/-- 手当て -/
system mending in strike reads clock, foes, foesBeforeMove := do
  for (healer, e) in foes.entries do
    if e.mending clock then
      for foe in foesBeforeMove.within mendRadius e.pos do
        if foe != healer then hit foe { mend := 3 }

assemble strike
end Game
