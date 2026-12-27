import Game.Strike
namespace Game
open Igata

variable [Tuning]

/-- 受ける -/
stage suffer (s : @& Scene names) (blows : @& Blows names) : Toll names :=
  let hurtOf (side : Side) : Array Nat := (blows.units.get side).foldRef #[] fun hurt r power => if power > 0 then hurt.push r.name else hurt
  { units := .of fun side => (s.armies.get side).units.sift fun r u =>
      match u.endure ((blows.units.get side).get r) with
      | some u => .stay u
      | none => .leave { pos := u.pos, was := u.kind, side }
    keeps := .of fun side => (s.armies.get side).keep.endure (blows.keeps.get side)
    hurt := .of hurtOf
    hurtKeeps := #[Side.mine, .theirs].filter fun side => blows.keeps.get side > 0 }

def birthPlace (side : Side) : Rand Vec2 := do
  let inward := (landSize * (0.5 : Float) - keepPlace side).angle
  return slideAlongRocks (keepPlace side) (keepPlace side + Vec2.polar 66 (inward + (← Rand.range (-0.8) 0.8)))

def welcome (side : Side) (born : Option Kind) (name : Nat) (units : Crowd.Sifted old (Troop foes) Fallen) : Rand (Crowd.Sifted old (Troop foes) Fallen) := do
  let some kind := born | return units
  let ore : OreId := { side, number := ← Rand.below oresPerSide }
  return units.join name (.raised kind (← birthPlace side) ore)

def Shot.retarget (remap : @& Crowd.Remap old new) (s : Shot old) : Option (Shot new) :=
  match s.mark with
  | .keep => some { s with mark := .keep }
  | .unit r => (remap.follow r).map fun r => { s with mark := .unit r.val }

/-- 入れ替わる -/
stage muster (c : @& Commanded) (s : Scene c.battle.names) (toll : @& Toll c.battle.names) : Rand Settled := do
  let b := c.battle
  let mine ← welcome .mine s.born.mine b.nextName toll.units.mine
  let theirs ← welcome .theirs s.born.theirs (b.nextName + 1) toll.units.theirs
  return { battle := {
    clock := b.clock, desk := b.desk, rival := b.rival, nextName := b.nextName + 2
    names := ⟨mine.names, theirs.names⟩
    armies := ⟨{ units := mine.kept.map (·.follow theirs.remap), gold := s.armies.mine.gold, keep := toll.keeps.mine.getD s.armies.mine.keep },
      { units := theirs.kept.map (·.follow mine.remap), gold := s.armies.theirs.gold, keep := toll.keeps.theirs.getD s.armies.theirs.keep }⟩
    shots := ⟨s.shots.mine.filterMap (·.retarget theirs.remap), s.shots.theirs.filterMap (·.retarget mine.remap)⟩
    chosen := b.chosen.filterMap fun r => (mine.remap.follow r).map (·.val) } }
end Game
