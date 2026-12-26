import Game.Stage
namespace Game
open Igata

def bladePosition (h : Hero) (clock i : Nat) : Vec2 :=
  h.pos + Vec2.polar 78 (clock.float * 0.07 + i.float * 6.2832 / h.arsenal.blades.val.float)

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
    s.props.pools.foldl (init := ledger) fun ledger pool =>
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
end Game
