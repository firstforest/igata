import Game.Stage
namespace Game
open Igata

def bladePosition (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.fastFloat * 0.07 + i.fastFloat * 6.2832 / h.arsenal.blades.val.fastFloat)

def nearestFrom (s : @& Scene names) (p : Vec2) (reach : Float) (struck : Array (Ref names)) : Option (Ref names) :=
  (s.nearBeforeMove.foldNear p reach (none : Option (Float × Ref names)) fun best r q =>
    let d := Vec2.dist2 p q
    if struck.any (·.index == r.index) || best.any (fun b => b.1 < d || (b.1 == d && b.2.index < r.index)) then best else some (d, r)).map (·.2)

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
stage strike : Scene names → Blows names

/-- 着弾 -/
system landing in strike reads landed := do
  for blow in landed do emit blow

/-- 回る刃 -/
system blades in strike reads clock, hero, nearBeforeMove := do
  if clock % 8 = 0 then
    for k in [0:hero.arsenal.blades.val] do
      nearBeforeMove.each (bladePosition hero clock k) 26 fun r _ => hit (.foe r) { power := 2 + hero.arsenal.power.val }

/-- 体当たり -/
system bump in strike reads hero, nearBeforeMove := do
  if nearBeforeMove.foldNear hero.pos 20 false fun _ _ _ => true then hit .hero { power := 1 }

/-- 雷 -/
system thunder in strike reads thunderPath, hero := do
  for r in thunderPath do hit (.foe r) { power := 5 + hero.arsenal.power.val }

/-- 毒の沼 -/
system pools in strike reads props.pools, hero, nearBeforeMove := do
  for pool in pools do
    everyoneNear nearBeforeMove hero pool.pos poolRadius fun target _ => hit target { venom := 20 }

/-- 衝撃波 -/
system wave in strike reads waveReach, hero, nearBeforeMove := do
  if let some reach := waveReach then
    nearBeforeMove.each hero.pos reach fun r q => hit (.foe r) { power := 1, push := .of ((q - hero.pos).unit * (14 : Float)) }

/-- 爆発 -/
system bursts in strike reads bursts, hero, nearBeforeMove := do
  for p in bursts do
    everyoneNear nearBeforeMove hero p burstRadius fun target q => hit target { power := 3, fire := 30, push := .of ((q - p).unit * (8 : Float)) }

/-- 手当て -/
system mending in strike reads clock, foes, nearBeforeMove := do
  foes.each fun self e => do
    if e.mending clock then
      nearBeforeMove.each e.pos mendRadius fun r _ => do
        unless r.index = self.index do hit (.foe r) { mend := 3 }

assemble strike
end Game
