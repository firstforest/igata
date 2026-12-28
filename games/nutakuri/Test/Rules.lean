import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def between (before after : World) (check : Round → Round → Except String Unit) : Except String Unit :=
  match before.phase.round?, after.phase.round? with
  | some a, some b => check a b
  | _, _ => return

def ended (p : Phase) : Bool := p matches .closing _ | .over _

def laws : Array Law := #[
  { name := "塗っても、壁と床は入れ替わらない"
    holds before after _ := between before after fun a b => do expect b.canvas.tally.whole = a.canvas.tally.whole },
  { name := "塗り手は、壁に入らない"
    holds before after _ := between before after fun _ b => do
      for side in [Side.mine, .theirs] do expect b.canvas.hasRoom (b.painters.get side).pos },
  { name := "時間が切れたら、広さは変わらない"
    holds before after _ := do
      if ended before.phase && ended after.phase then
        between before after fun a b => do
          expect a.canvas.tally.mine = b.canvas.tally.mine
          expect a.canvas.tally.theirs = b.canvas.tally.theirs }]

def middle : Vec2 := ⟨480, 100⟩

def painted (coat : Option Side) : Canvas :=
  match coat with
  | some side => (Canvas.of atelier).paint { side, center := middle, radius := 160 }
  | none => .of atelier

def studio (coat : Option Side) (tank : Tank := .full) : Round :=
  let pos : Vec2 := if coat.isSome then middle else ⟨300, 408⟩
  { Round.on atelier with canvas := painted coat, painters := { (Round.on atelier).painters with mine := .standing (((Painter.Standing.appear pos ⟨1, 0⟩).shoot tank 1).ready) } }

def playing (round : Round) (left : Pos := roundSteps) : World :=
  { rng := ⟨1⟩, effects := {}, phase := .playing (Phase.Title.boot.begin round left) }

def round : Script World Cue Round := do
  let some r := (← world).phase.round? | throw "塗り合いが始まっていない"
  return r

def mine : Script World Cue Painter := return (← round).painters.mine

def walked (coat : Option Side) (dive : Bool := false) : Float :=
  let start := (studio coat).painters.mine
  let order : Order := { walk := ⟨1, 0⟩, look := none, spray := none, dive }
  Vec2.dist start.pos ((List.range 10).foldl (fun p _ => p.walk .mine order (painted coat)) start).pos

def scenarios : Array Scenario := #[
  { name := "撃つと、インクが減り、落ちた床が自分の色になる"
    start := playing (studio none)
    script := do
      let goal := (← round).camera.toScreen ⟨460, 408⟩
      expect (← round).canvas.at ⟨460, 408⟩ = Cell.floor none
      hold [.look, .spray] 30 goal
      expect (← mine).tank.val < tankSize
      wait 40
      expect (← round).canvas.at ⟨460, 408⟩ = Cell.floor (some .mine) },
  { name := "相手の色も、塗り返せる"
    start := playing (studio (some .theirs))
    script := do
      let place := middle + ⟨100, 0⟩
      hold [.look, .spray] 30 ((← round).camera.toScreen place)
      expect (← round).canvas.at place = Cell.floor (some .mine) },
  { name := "同じ時に落ちた2つの色は、重なった所を変えない"
    start := playing (studio none)
    script := do
      let left : Splat := { side := .mine, center := ⟨300, 408⟩, radius := 30 }
      let right : Splat := { side := .theirs, center := ⟨330, 408⟩, radius := 30 }
      let canvas := (painted none).soak #[left, right]
      expect canvas.at ⟨316, 404⟩ = Cell.floor none
      expect canvas.at ⟨284, 404⟩ = Cell.floor (some .mine)
      expect canvas.at ⟨348, 404⟩ = Cell.floor (some .theirs) },
  { name := "相手の色、まだの床、自分の色、潜る、の順に速い"
    start := playing (studio none)
    script := do
      expect walked (some .theirs) < walked none
      expect walked none < walked (some .mine)
      expect walked (some .mine) < walked (some .mine) (dive := true) },
  { name := "空のインクでは撃てず、潜ると戻る"
    start := playing (studio (some .mine) (tank := 0))
    script := do
      hold [.look, .spray] 3 ⟨700, 160⟩
      expect ((← round).drops.filter (·.side = .mine)).size = 0
      hold [.dive] 2
      expect (← mine) matches .submerged _
      hold [.dive] 80
      expect (← mine).tank = Tank.full },
  { name := "自分の色でない床では、潜れない"
    start := playing (studio none)
    script := do
      hold [.dive] 5
      expect (← mine) matches .standing _ },
  { name := "潜ったまま自分の色を出ると、浮かぶ"
    start := playing (studio (some .mine))
    script := do
      hold [.dive] 2
      hold [.dive, .walk .right] 60
      expect (← mine) matches .standing _ },
  { name := "潜っても、次に撃てるまでの間は縮まない"
    start := playing (studio (some .mine))
    script := do
      let order : Order := { walk := .zero, look := none, spray := none, dive := true }
      let s := (Painter.Standing.appear middle ⟨1, 0⟩).shoot .full 30
      let after := (Painter.walk (.standing s) .mine order (painted (some .mine))).walk .mine { order with dive := false } (painted (some .mine))
      match after with
      | .standing s => expect s.cooldown.map (·.val) = some 28
      | .submerged _ => throw "浮かばない" },
  { name := "インクは、狙った所の近くに落ちる"
    start := playing (studio none)
    script := do
      let s := Painter.Standing.appear ⟨300, 408⟩ ⟨1, 0⟩
      for seed in [0:20] do
        let (d, _) := (s.launch .mine ⟨400, 408⟩ : Rand Drop) ⟨seed.toUInt32⟩
        expect Vec2.dist (d.pos + d.stride * d.flight.val.fastFloat) ⟨400, 408⟩ < 100 * scatter.val * 1.5 + dropSpeed.val },
  { name := "始まる前から押しているボタンでは、撃たない"
    start := playing (studio none)
    script := do
      hold [.spray] 5
      hold [.spray, .again] 1
      hold [.spray] 20
      expect (← mine).tank = Tank.full
      expect (← round).drops.all (·.side = .theirs) },
  { name := "何もしないと、相手が塗り広げて負け、決定でもう一度始まる"
    start := init 1
    script := do
      ui [.accept] 1
      waitFor "負ける" 4000 fun _ cues => cues.any (· matches .result .lost)
      let tally := (← round).canvas.tally
      expect tally.theirs * 100 > tally.whole * 35
      ui [.accept] 1
      expect (← world).phase matches .playing _
      expect (← round).canvas.tally.theirs = 0 },
  { name := "広く塗った方が勝ち、同じなら引き分け"
    start := playing (studio (some .mine)) (left := 1)
    script := do
      waitFor "勝つ" 200 fun _ cues => cues.any (· matches .result .won)
      expect (painted none).tally.verdict = Verdict.drawn
      expect (painted (some .theirs)).tally.verdict = Verdict.lost }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
