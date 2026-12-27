import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def play? (w : World) : Option Play := match w.phase with | .playing p => some p.play | _ => none

def rocksAndPits (b : Board) : Nat × Nat := (b.count (·.piece? = some .rock), b.count (· matches .pit))

def laws : Array Law := #[
  { name := "一手で、手数は1つだけ増えるか減る。やりなおすと0になる"
    holds before after _ := do
      if let (some a, some b) := (play? before, play? after) then
        expect b.moves = 0 || (b.moves ≤ a.moves + 1 && a.moves ≤ b.moves + 1) },
  { name := "岩が減るのは、穴をうめた時だけ"
    holds _ after _ := do
      if let some p := play? after then
        let (rocks, pits) := rocksAndPits p.now.board
        let (rocks₀, pits₀) := rocksAndPits p.level.level.start.board
        expect rocks + pits₀ = rocks₀ + pits },
  { name := "解けた面は、最短より少ない手数にならない"
    holds _ after _ := do
      for (id : LevelId) in List.finRange levelCount do
        if let some best := after.kept.records.of? id.level.mark then expect best.val ≥ id.level.shortest.val }]

def letters (b : Board) : String := .ofList <| b.cells.toList.map fun
  | .wall => '#'
  | .pit => 'x'
  | .floor none => '.'
  | .goal .blue none => 'A'
  | .goal .red none => 'B'
  | .goal .blue (some _) => 'C'
  | .goal .red (some _) => 'D'
  | .floor (some .rock) => 'o'
  | .floor (some (.ball .blue)) => 'a'
  | .floor (some (.ball .red)) => 'b'

def shortestWay (level : LevelId) (atMost : Nat) : Option (List Dir) := Id.run do
  let mut seen := #[letters level.level.start.board]
  let mut edge : Array (Play × List Dir) := #[(.start level, [])]
  for _ in [0:atMost] do
    let mut next := #[]
    for (play, way) in edge do
      for dir in (Listed.all : Array Dir) do
        match (takeTurn dir play).1 with
        | .ended _ _ (.solved _) _ => return some (dir :: way).reverse
        | .ongoing play =>
          let name := letters play.now.board
          unless seen.contains name do
            seen := seen.push name
            next := next.push (play, dir :: way)
        | _ => pure ()
    edge := next
  return none

def tap (action : Action.Held) : Script World Cue Unit := do hold [action] 1; wait 1
def choose (key : UiKey) : Script World Cue Unit := do ui [key] 1; wait 1

def solve (level : LevelId) : Script World Cue Unit := do
  let some way := shortestWay level 20 | throw "20手では解けない"
  expect way.length = level.level.shortest.val
  for dir in way do tap (.tilt dir)
  waitFor "解ける" 200 fun _ cues => cues.any (· matches .cleared)
  expect (← world).kept.records.of? level.level.mark = some level.level.shortest

def opened (level : LevelId) : World :=
  { init 1 with phase := .playing (Phase.Choosing.boot.begin level) }

def solvable (level : LevelId) : Scenario :=
  { name := s!"{level.val + 1}面は、最短{level.level.shortest.val}手で解ける", start := opened level, script := solve level }

def playing : Script World Cue Play := do
  let some p := play? (← world) | throw "解いている途中ではない"
  return p

def scenarios : Array Scenario := (Array.finRange levelCount).map solvable ++ #[
  { name := "動かせない向きは、手数にならない"
    start := opened 0
    script := do
      tap (.tilt .left)
      tap (.tilt .left)
      expect (← playing).moves = 1 },
  { name := "もどすと、前の盤に戻る"
    start := opened 0
    script := do
      let before := letters (← playing).now.board
      tap (.tilt .left)
      expect letters (← playing).now.board ≠ before
      tap .undo
      expect letters (← playing).now.board = before
      expect (← playing).moves = 0 },
  { name := "玉を落としたら、落とす前から続けられる"
    start := opened 3
    script := do
      let before := letters (← playing).now.board
      tap (.tilt .up)
      tap (.tilt .left)
      waitFor "落ちる" 200 fun _ cues => cues.any (· matches .lost)
      tap .undo
      expect (← playing).moves = 1
      tap .undo
      expect letters (← playing).now.board = before },
  { name := "選ぶ画面は、矢印と決定だけで遊べる"
    start := init 1
    script := do
      choose (.move .down)
      choose (.move .right)
      choose .accept
      expect (← playing).level.val = 5 },
  { name := "配色は、解いている途中でも変えられ、一回りすると戻る"
    start := opened 0
    script := do
      tap (.tilt .left)
      for theme in [Theme.dusk, .beach, .night] do
        tap .repaint
        expect (← world).kept.theme = theme
      expect (← playing).moves = 1 },
  { name := "残した時の配色が無くなっていても、記録は読める"
    start := init 1
    script := do
      let kept := (← world).kept
      let words := (Savable.write kept).map fun word => if word = "night" then "gone" else word
      expect ((Savable.read words : Option (Kept × List String)).map fun (k, _) => Savable.write k) = some (Savable.write kept) }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
