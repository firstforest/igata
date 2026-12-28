import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def laws : Array Law := #[
  { name := "塗っても、壁と床は入れ替わらない"
    holds before after _ := do expect after.round.canvas.tally.whole = before.round.canvas.tally.whole },
  { name := "塗り手は、壁に入らない"
    holds _ after _ := do expect after.round.canvas.hasRoom after.round.painter.pos },
  { name := "潜っているのは、自分の色の上だけ"
    holds _ after _ := do
      if let .submerged s := after.round.painter then expect after.round.canvas.at s.pos = Cell.floor (some .mine) }]

def middle : Vec2 := ⟨480, 100⟩

def studio (coat : Option Side) (tank : Tank := .full) : World :=
  let canvas := match coat with
    | some side => (Canvas.of atelier).paint side middle 160
    | none => (Canvas.of atelier).paint .mine ⟨72, 408⟩ 20
  let pos := if coat.isSome then middle else ⟨300, 408⟩
  { rng := ⟨1⟩, effects := {}, round := { clock := 0, canvas, drops := #[], painter := .standing (((Painter.Standing.appear pos).shoot tank 1).ready) } }

def round : Script World Cue Round := return (← world).round

def walked (coat : Option Side) (dive : Option Holding := none) : Float :=
  let { rng, round, .. } := studio coat
  let action : Action := { walk := ⟨1, 0⟩, look := none, spray := none, dive, again := false }
  let after := (List.range 10).foldl (fun (round, rng) _ => let ((next, _), rng) := stepRound action round rng; (next.round, rng)) (round, rng)
  Vec2.dist round.painter.pos after.1.painter.pos

def scenarios : Array Scenario := #[
  { name := "撃つと、インクが減り、落ちた床が自分の色になる"
    start := studio none
    script := do
      let goal := (← round).camera.toScreen ⟨460, 408⟩
      expect (← round).canvas.at ⟨460, 408⟩ = Cell.floor none
      hold [.look, .spray] 30 goal
      expect (← round).painter.tank.val < tankSize
      wait 40
      expect (← round).canvas.at ⟨460, 408⟩ = Cell.floor (some .mine) },
  { name := "相手の色も、塗り返せる"
    start := studio (some .theirs)
    script := do
      let place := middle + ⟨100, 0⟩
      let before := (← round).canvas.tally.theirs
      hold [.look, .spray] 30 ((← round).camera.toScreen place)
      wait 40
      expect (← round).canvas.at place = Cell.floor (some .mine)
      expect (← round).canvas.tally.theirs < before },
  { name := "相手の色、まだの床、自分の色、潜る、の順に速い"
    start := studio none
    script := do
      expect walked (some .theirs) < walked none
      expect walked none < walked (some .mine)
      expect walked (some .mine) < walked (some .mine) (some .going) },
  { name := "空のインクでは撃てず、潜ると戻る"
    start := studio (some .mine) (tank := 0)
    script := do
      hold [.look, .spray] 3 ⟨700, 160⟩
      expect (← round).drops.size = 0
      hold [.dive] 2
      expect (← round).painter matches .submerged _
      waitWithDive
      expect (← round).painter.tank = Tank.full },
  { name := "自分の色でない床では、潜れない"
    start := studio none
    script := do
      hold [.dive] 5
      expect (← round).painter matches .standing _ },
  { name := "潜ったまま自分の色を出ると、浮かぶ"
    start := studio (some .mine)
    script := do
      hold [.dive] 2
      hold [.dive, .walk .right] 60
      expect (← round).painter matches .standing _ },
  { name := "はじめから塗ると、床が戻る"
    start := studio (some .mine)
    script := do
      hold [.again] 1
      expect (← round).canvas.tally.mine = 0
      expect (← round).clock = 0 }]
where
  waitWithDive : Script World Cue Unit := hold [Action.Held.dive] 80

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
