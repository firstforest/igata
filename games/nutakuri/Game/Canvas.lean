import Igata
namespace Game
open Igata

/-- 陣営 -/
inductive Side
  /-- 自分 -/
  | mine
  /-- 相手 -/
  | theirs
deriving DecidableEq, Repr

/-- 升 -/
inductive Cell
  /-- 壁 -/
  | wall
  /-- 床。塗った陣営を持つ -/
  | floor (coat : Option Side)
deriving DecidableEq, Repr

def Cell.coated (side : Side) : Cell → Cell
  | .wall => .wall
  | .floor _ => .floor (some side)

abbrev blockCols : Nat := 20
abbrev blockRows : Nat := 10
abbrev cellsPerBlock : Nat := 6
abbrev cols : Nat := 120
abbrev rows : Nat := 60

/-- 塗る升 -/
abbrev Spot := Igata.Spot cols rows
/-- 地図の升 -/
abbrev Block := Igata.Spot blockCols blockRows

def blockSize : Float := 48

/-- 地図 -/
structure Plan where
  /-- 升目 -/
  blocks : Tiles blockCols blockRows Cell
  /-- 始まる升 -/
  start : Block

namespace Plan
private def cell? : Char → Option Cell
  | '#' => some .wall
  | '.' | 'P' => some (.floor none)
  | '~' => some (.floor (some .theirs))
  | _ => none

def read (map : List String) : Reading Plan := do
  let chart ← Chart.read blockCols blockRows map
  return { blocks := ← chart.tiles cell?, start := ← chart.only 'P' "始まる所" }

def draw (map : List String) (readable : (read map).sound := by read_map) : Plan := (read map).get readable
end Plan

def atelier : Plan := .draw [
  "####################",
  "#........~~~~......#",
  "#..##....~~~~..##..#",
  "#..#............#..#",
  "#.......#..#....~~~#",
  "#.......#..#....~~~#",
  "#..#............#..#",
  "#..##..........##..#",
  "#P.................#",
  "####################"]

def Spot.block (s : Spot) : Block :=
  { x := ⟨s.x.val / cellsPerBlock, by have := s.x.isLt; simp only [cols, blockCols, cellsPerBlock] at *; omega⟩
    y := ⟨s.y.val / cellsPerBlock, by have := s.y.isLt; simp only [rows, blockRows, cellsPerBlock] at *; omega⟩ }

/-- 塗れる床 -/
structure Canvas where
  private mk ::
  /-- 升目 -/
  cells : TileMap cols rows Cell

/-- 同じ色が横に続く所 -/
structure Streak where
  /-- 陣営 -/
  side : Side
  /-- 左端 -/
  first : Spot
  /-- 右端 -/
  last : Spot

/-- 塗った広さ -/
structure Tally where
  /-- 自分 -/
  mine : Nat := 0
  /-- 相手 -/
  theirs : Nat := 0
  /-- まだの所 -/
  bare : Nat := 0

def Tally.whole (t : Tally) : Nat := t.mine + t.theirs + t.bare
def Tally.add (t : Tally) : Cell → Tally
  | .wall => t
  | .floor none => { t with bare := t.bare + 1 }
  | .floor (some .mine) => { t with mine := t.mine + 1 }
  | .floor (some .theirs) => { t with theirs := t.theirs + 1 }

namespace Canvas
def of (plan : Plan) : Canvas := ⟨{ tileSize := blockSize / cellsPerBlock.fastFloat, tiles := .ofFn fun (s : Spot) => plan.blocks[s.block] }⟩
def «at» (c : @& Canvas) (p : Vec2) : Cell := c.cells.at p
def center (c : @& Canvas) (s : Spot) : Vec2 := c.cells.center s
def cellSize (c : @& Canvas) : Float := c.cells.tileSize
def area (c : @& Canvas) : Area := c.cells.area

@[inline] private def foldSpots (first last : Spot) (init : α) (f : α → Spot → α) : α := Id.run do
  let mut acc := init
  for hy : y in [first.y.val : last.y.val + 1] do
    for hx : x in [first.x.val : last.x.val + 1] do
      acc := f acc ⟨⟨x, Nat.lt_of_lt_of_le hx.upper last.x.isLt⟩, ⟨y, Nat.lt_of_lt_of_le hy.upper last.y.isLt⟩⟩
  return acc

@[inline] private def foldAll (init : α) (f : α → Spot → α) : α := foldSpots ⟨0, 0⟩ ⟨Fin.last _, Fin.last _⟩ init f

def paint (c : Canvas) (side : Side) (center : Vec2) (radius : Float) : Canvas :=
  let around : Vec2 := ⟨radius, radius⟩
  let first := c.cells.under (center - around)
  let last := c.cells.under (center + around)
  let { tileSize, tiles } := c.cells
  let middle (i : Nat) : Float := (i.fastFloat + 0.5) * tileSize
  ⟨{ tileSize, tiles := foldSpots first last tiles fun tiles s =>
      if Vec2.dist2 ⟨middle s.x.val, middle s.y.val⟩ center < radius * radius then tiles.set s (tiles[s].coated side) else tiles }⟩

def tally (c : @& Canvas) : Tally := foldAll {} fun t s => t.add c.cells[s]

def streaks (c : @& Canvas) : Array Streak :=
  let (done, open?) := foldAll ((#[], none) : Array Streak × Option Streak) fun (done, open?) s =>
    match c.cells[s], open? with
    | .floor (some side), some streak =>
      if streak.side = side ∧ streak.first.y = s.y then (done, some { streak with last := s }) else (done.push streak, some { side, first := s, last := s })
    | .floor (some side), none => (done, some { side, first := s, last := s })
    | _, some streak => (done.push streak, none)
    | _, none => (done, none)
  done ++ open?.toArray

private def Cell.letter : Cell → Char | .wall => '#' | .floor none => '.' | .floor (some .mine) => 'm' | .floor (some .theirs) => 't'
instance : Repr Canvas := ⟨fun c _ => repr (foldAll "" fun line s => line.push (Cell.letter c.cells[s]))⟩
end Canvas
end Game
