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
        if let some best := after.progress.bestOf id then expect best.val ≥ id.level.shortest.val }]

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

def tap (b : Button) : Script World Cue Unit := do hold [b] 1; wait 1

def solve (level : LevelId) : Script World Cue Unit := do
  let some way := shortestWay level 20 | throw "20手では解けない"
  expect way.length = level.level.shortest.val
  for dir in way do tap dir.key
  waitFor "解ける" 200 fun _ cues => cues.any (· matches .cleared)
  expect (← world).progress.bestOf level = some level.level.shortest

def opened (level : LevelId) : World :=
  { phase := .playing (Phase.Choosing.boot.begin level), progress := .none, effects := {} }

def solvable (level : LevelId) : Scenario :=
  { name := s!"{level.val + 1}面は、最短{level.level.shortest.val}手で解ける", start := opened level, script := solve level }

def playing : Script World Cue Play := do
  let some p := play? (← world) | throw "解いている途中ではない"
  return p

def swipe (points : List Vec2) : Array Dir := Id.run do
  let mut finger : Finger := .up .release
  let mut dirs := #[]
  for (pointer, k) in points.zipIdx do
    let click := Button.click.mask
    let (next, dir) := finger.sense { held := click, fresh := if k = 0 then click else 0, pointer }
    finger := next
    dirs := dirs ++ dir.toArray
  return dirs

def feed (w : World) (inputs : List Input) : World := inputs.foldl (step · · |>.1) w

def scenarios : Array Scenario := (Array.finRange levelCount).map solvable ++ #[
  { name := "動かせない向きは、手数にならない"
    start := opened 0
    script := do
      tap .left
      tap .left
      expect (← playing).moves = 1 },
  { name := "もどすと、前の盤に戻る"
    start := opened 0
    script := do
      let before := letters (← playing).now.board
      tap .left
      expect letters (← playing).now.board ≠ before
      tap .one
      expect letters (← playing).now.board = before
      expect (← playing).moves = 0 },
  { name := "玉を落としたら、落とす前から続けられる"
    start := opened 3
    script := do
      let before := letters (← playing).now.board
      tap .up
      tap .left
      waitFor "落ちる" 200 fun _ cues => cues.any (· matches .lost)
      tap .one
      expect (← playing).moves = 1
      tap .one
      expect letters (← playing).now.board = before },
  { name := "選ぶ画面は、矢印と決定だけで遊べる"
    start := init 1
    script := do
      tap .down
      tap .right
      tap .confirm
      expect (← playing).level.val = 5 },
  { name := "1回はらうと、途中で向きが変わっても1手だけ"
    start := init 1
    script := do
      expect swipe [⟨100, 100⟩, ⟨120, 100⟩, ⟨160, 100⟩, ⟨160, 180⟩, ⟨60, 180⟩] = #[Dir.right]
      expect swipe [⟨100, 100⟩, ⟨105, 40⟩] = #[Dir.up]
      expect (swipe [⟨100, 100⟩, ⟨110, 100⟩]).isEmpty },
  { name := "触れている間にもどすと、離した後の動きでは転がらない"
    start := opened 0
    script := do
      let click := Button.click.mask
      let undo := Button.one.mask
      let after := feed (← world) [
        { held := click, fresh := click, pointer := ⟨480, 270⟩ },
        { held := undo, fresh := undo, pointer := ⟨480, 270⟩ },
        { held := 0, fresh := 0, pointer := ⟨600, 270⟩ }]
      expect (play? after).any (·.moves = 0) }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
