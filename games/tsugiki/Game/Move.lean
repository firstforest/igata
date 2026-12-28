import Game.Stage
import Game.Actions
namespace Game
open Igata

variable [Tuning]

def pace (clock : Nat) : Float := foeSpeed.val * (1 + hurrying.val / 100 * (clock / 1800).fastFloat)

def moveFoe (pace : Float) (hero : Vec2) (g : @& Grid names) (r : Ref names) (e : Enemy.Alive) : Enemy.Alive :=
  let stride := (hero - e.pos).unit * (e.body.speed * pace)
  let shove := g.awayFromCrowdUnboxed r e.pos 20
  e.moveTo (e.pos + stride + e.carried + shove * push.val)

/-- 置いていかれた敵は、主人公の行く手へ回りこむ -/
def catchUp (hero : Vec2) (e : Enemy.Alive) : Enemy.Alive :=
  if Vec2.dist hero e.pos > 850 then e.moveTo (hero + (hero - e.pos).unit * (620 : Float)) else e

def shotRadius : Float := 6

def moveShot (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (s : Shot names) : Option (Shot names) × Array (Ref names × Nat) :=
  match s.tick with
  | none => (none, #[])
  | some s =>
    let s := s.moveBy (s.dir * shotSpeed.val)
    let touched := g.foldNear s.pos 34 #[] fun acc r q =>
      if Vec2.dist s.pos q < (foes.get r).body.radius + shotRadius && !s.struck.contains r then acc.push r else acc
    let bitten := touched.extract 0 s.bite.val
    let landed := bitten.map fun r => (r, s.power)
    match s.bite.sub? bitten.size with
    | some bite => (some { s with bite, struck := s.struck ++ bitten }, landed)
    | none => (none, landed)

def moveShots (foes : @& Crowd names Enemy.Alive) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) × Array (Ref names × Nat) :=
  shots.foldl (init := (Array.emptyWithCapacity shots.size, #[])) fun (keep, landed) s =>
    let (s', hits) := moveShot foes g s
    (match s' with | some s => keep.push s | none => keep, landed ++ hits)

/-- 近い敵から順に狙う。敵より弾が多ければ、角度をずらして重ねる -/
def fireAtNearest (hero : Hero) (a : Arsenal) (g : @& Grid names) (shots : Array (Shot names)) : Array (Shot names) :=
  let near := g.foldNear hero.pos 420 (#[] : Array (Float × Ref names)) fun acc r q => acc.push (Vec2.dist2 hero.pos q, r)
  let targets := (near.qsort fun a b => a.1 < b.1 || (a.1 == b.1 && a.2.isBefore b.2)).extract 0 a.volley
  if targets.isEmpty then shots else
    (List.range a.volley).foldl (init := shots) fun shots i =>
      match targets[i % targets.size]? with
      | none => shots
      | some (_, r) =>
        let lap := i / targets.size
        let turn := ((lap + 1) / 2).fastFloat * (if lap % 2 = 0 then 0.14 else -0.14)
        let dir := Vec2.polar 1 ((g.pos r - hero.pos).angle + turn)
        shots.push { pos := hero.pos, dir, left := 55, power := a.might, bite := .add 1 a.pierce, struck := #[] }

def Hero.steer (h : Hero) (dir : Vec2) : Hero :=
  { h.moveBy (dir * heroSpeed.val + h.carried) with facing := if dir.len2 > 0 then dir else h.facing }

/-- 動く -/
stage move (action : Action) (b : Battle) : Scene b.names :=
  match b with
  | { clock, hero, canopy, names, foes, props, nextName, cooldown, kills, found } =>
    let arsenal := canopy.arsenal
    let hero := hero.steer action.walk
    let foes := foes.map (catchUp hero.pos)
    let foesBeforeMove := Grid.build 24 foes
    let foes := foes.mapRef (moveFoe (pace clock) hero.pos foesBeforeMove)
    let before := props.shots.size
    let shots := if cooldown = 0 then fireAtNearest hero arsenal foesBeforeMove props.shots else props.shots
    let fired := shots.size > before
    let (shots, landed) := moveShots foes foesBeforeMove shots
    { clock := clock + 1, hero, still := action.walk.len2 == 0, canopy, arsenal, foes, foesBeforeMove, landed, fired, nextName, kills, found
      bursting := props.blasts
      cooldown := if fired then max 3 (fireEvery.nat * 4 / (4 + arsenal.haste)) else cooldown - 1
      props := { props with shots, blasts := #[] } }
end Game
