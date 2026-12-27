import Game.Field
namespace Game
open Igata

/-- 走る -/
trait Runner where
  /-- 向き -/
  facing : LeftRight
  /-- 横の速さ -/
  run : Float
  /-- 行きたい向きへ速さを変える -/
  action steer (s : Self) (toward : Option LeftRight) (top change : Float) : Self :=
    let goal := match toward with | some side => side.sign * top | none => 0
    let gap := goal - s.run
    { facing := toward.getD s.facing, run := if gap.abs ≤ change then goal else s.run + (if gap > 0 then change else -change) }
  /-- 壁で止まる -/
  action halt (s : Self) : Self := { facing := s.facing, run := 0 }
end Game
