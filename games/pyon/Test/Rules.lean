import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def trip? (w : World) : Option Trip := match w.phase with | .playing p => some p.trip | _ => none

def laws : Array Law := #[
  { name := "カエルは、土にめりこまない"
    holds _ after _ := do
      if let some t := trip? after then expect !t.field.buried Frog.half t.frog.pos },
  { name := "カエルは、1ステップで1升より遠くへ動かない"
    holds before after cues := do
      if let (some a, some b) := (trip? before, trip? after) then
        unless cues.any Cue.replacesView do expect Vec2.dist a.frog.pos b.frog.pos < tile },
  { name := "集めたしずくは、気絶しても減らない"
    holds before after cues := do
      if let (some a, some b) := (trip? before, trip? after) then
        unless cues.any (· matches .start) do expect b.drops.length ≤ a.drops.length },
  { name := "戻る所は、後ろへ下がらない"
    holds before after cues := do
      if let (some a, some b) := (trip? before, trip? after) then
        unless cues.any (· matches .start) do expect a.home.x ≤ b.home.x },
  { name := "画面は、道の外を映さない"
    holds _ after _ := do
      if let some t := trip? after then
        let seen := after.effects.eye.shown
        expect seen.corner.x > -0.01
        expect seen.corner.y > -0.01
        expect seen.farCorner.x < t.field.size.x + 0.01
        expect seen.farCorner.y < t.field.size.y + 0.01 }]

def press (toward : Option Side) (jump : Bool) (was : Bool) : Action :=
  { run := ⟨(toward.map Side.sign).getD 0, 0⟩
    jump := if jump then some (if was then .going else .began) else none
    leave := false }

abbrev Move := Option Side × Bool

structure Path where
  trip : Trip
  jumping : Bool
  way : List Move := []

inductive Reached | goal (way : List Move) | path (p : Path) | dead

def stride : Nat := 12

def Path.follow (p : Path) (toward : Option Side) (jump : Bool) : Reached := Id.run do
  let mut p := { p with way := (toward, jump) :: p.way }
  for _ in [0:stride] do
    match (stepTrip (press toward jump p.jumping) p.trip).1 with
    | .ongoing trip => p := { p with trip, jumping := jump }
    | .fainted .. => return .dead
    | .arrived .. => return .goal p.way.reverse
  return .path p

def Path.place (p : Path) : Int × Int × Bool :=
  let pos := p.trip.frog.pos
  ((pos.x / 14).toInt64.toInt, (pos.y / 14).toInt64.toInt, p.jumping)

def Path.ahead (a b : Path) : Bool := a.trip.frog.pos.x > b.trip.frog.pos.x
def Path.standing (p : Path) : Bool := p.trip.frog matches .standing _

def wayFrom (start : Trip) (rounds width : Nat) : Except Float (List Move) := Id.run do
  let mut edge : Array Path := #[{ trip := start, jumping := false }]
  let mut best := 0
  for _ in [0:rounds] do
    let mut next : Array Path := #[]
    let mut seen : List (Int × Int × Bool) := []
    for p in edge do
      for toward in [some Side.right, none, some .left] do
        for jump in [true, false] do
          match p.follow toward jump with
          | .goal way => return .ok way
          | .dead => pure ()
          | .path q =>
            unless seen.contains q.place do
              seen := q.place :: seen
              best := max best q.trip.frog.pos.x
              next := next.push q
    let (standing, flying) := next.partition Path.standing
    edge := (standing.qsort Path.ahead).extract 0 width ++ (flying.qsort Path.ahead).extract 0 width
  return .error best

def playing : Script World Cue Trip := do
  let some t := trip? (← world) | throw "道の途中ではない"
  return t

def opened (course : CourseId) : World :=
  { phase := .playing (Phase.Choosing.boot.begin course), records := .blank, effects := {} }

def graduated : World :=
  let w := init 1
  { w with records := w.records.record (0 : CourseId).course.mark { steps := 900, drops := 5 } Best.both |>.record (0 : CourseId).course.mark { steps := 1000, drops := 7 } Best.both }

def passable (course : CourseId) : Scenario :=
  { name := s!"{course.val + 1}の道は、池まで行ける"
    start := opened course
    script := do
      match wayFrom (← playing) 300 16 with
      | .error best => throw s!"左から{best / tile}升目より先へ行けない"
      | .ok way =>
        for (toward, jump) in way do
          let run : List Action.Held := match toward with | some .left => [.run .left] | some .right => [.run .right] | none => []
          if trip? (← world) |>.isSome then hold (run ++ if jump then [.jump] else []) stride
        waitFor "成績が出る" 200 fun w _ => w.phase matches .cleared _
        expect ((← world).records.of? course.course.mark).isSome }

def highest (steps : Nat) : Script World Cue Float := do
  wait 30
  let ground := (← playing).frog.pos.y
  hold [Action.Held.jump] steps
  let mut top := ground
  for _ in [0:60] do
    wait 1
    top := min top (← playing).frog.pos.y
  return ground - top

def scenarios : Array Scenario := (Array.finRange courseCount).map passable ++ #[
  { name := "長く押すと高く、短く押すと低く跳ぶ"
    start := opened 0
    script := do
      let low ← highest 3
      let high ← highest 30
      expect low < tile * 2
      expect high > tile * 3 },
  { name := "跳んでいる途中では、もう一度跳べない"
    start := opened 0
    script := do
      wait 30
      hold [Action.Held.jump] 6
      wait 6
      hold [Action.Held.jump] 1
      expect !(← get).lastCues.any (· matches .jump _) },
  { name := "着地の少し前に押しても、着地してすぐ跳ぶ"
    start := opened 0
    script := do
      wait 30
      hold [Action.Held.jump] 1
      waitFor "落ち始める" 60 fun w _ => (trip? w).any (·.frog matches .falling _)
      waitFor "地面の近くまで落ちる" 60 fun w _ => (trip? w).any fun t => (t.field.tilePerch? Frog.half t.frog.pos 20).isSome
      hold [Action.Held.jump] 1
      waitFor "跳ぶ" 6 fun _ cues => cues.any (· matches .jump _) },
  { name := "足を踏み外した直後なら跳べる"
    start := opened 0
    script := do
      let mut left := 400
      while left > 0 && !(trip? (← world)).any (·.frog matches .falling { grace := some _, .. }) do
        hold [Action.Held.run .right] 1
        left := left - 1
      hold [Action.Held.run .right, .jump] 1
      expect (← get).lastCues.any (· matches .jump _) },
  { name := "穴に落ちると気絶し、戻る所から続く"
    start := opened 0
    script := do
      for _ in [0:300] do
        if trip? (← world) |>.isSome then hold [Action.Held.run .right] 1
      waitFor "起き上がる" 400 fun _ cues => cues.any (· matches .revive)
      expect (← playing).faints = 1
      expect (← playing).frog.pos.x < tile * 3 },
  { name := "残した成績は、開き直しても読める"
    start := graduated
    script := do
      let some again := restore (init 1) (saved (← world)) | throw "読めない"
      expect (((again.records.of? (0 : CourseId).course.mark).map (·.steps)) = some 900)
      expect (((again.records.of? (0 : CourseId).course.mark).map (·.drops)) = some 7)
      expect (again.records.of? (1 : CourseId).course.mark).isNone },
  { name := "形の違う成績と、途中で切れた成績は読まない"
    start := graduated
    script := do
      let text := saved (← world)
      for broken in ["", "Nat 1", text.replace "steps" "ticks", text ++ " 1", " ".intercalate (text.splitOn " ").dropLast, text.replace "900" "-900"] do
        expect (restore (init 1) broken).isNone },
  { name := "地図を直した道の成績は、残っていても使わない"
    start := graduated
    script := do
      expect ((← world).records.of? (.of ["P..G", "####"])).isNone },
  { name := "選ぶ画面は、矢印と決定だけで遊べる"
    start := init 1
    script := do
      ui [.move .right] 1
      wait 1
      ui [.move .down] 1
      wait 1
      ui [.move .up] 1
      wait 1
      ui [.accept] 1
      expect (← playing).course.val = 1 }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
