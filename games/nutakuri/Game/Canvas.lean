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

def Side.other : Side → Side | .mine => .theirs | .theirs => .mine

/-- 両陣営 -/
structure Both (f : Side → Type) where
  /-- 自分 -/
  mine : f .mine
  /-- 相手 -/
  theirs : f .theirs

instance [Repr (f .mine)] [Repr (f .theirs)] : Repr (Both f) := ⟨fun b _ => "{ mine := " ++ repr b.mine ++ ", theirs := " ++ repr b.theirs ++ " }"⟩

namespace Both
variable {f : Side → Type}
@[inline] def get (b : @& Both f) : (side : Side) → f side | .mine => b.mine | .theirs => b.theirs
@[inline] def of (make : (side : Side) → f side) : Both f := ⟨make .mine, make .theirs⟩
@[inline] def ofM [Monad m] (make : (side : Side) → m (f side)) : m (Both f) := return ⟨← make .mine, ← make .theirs⟩
end Both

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

/-- 地図。半回転しても同じ形 -/
structure Plan where
  /-- 升目 -/
  blocks : Tiles blockCols blockRows Cell
  /-- 自分の始まる升 -/
  start : Block

def Block.turned (b : Block) : Block := { x := b.x.rev, y := b.y.rev }
def Plan.startOf (p : Plan) : Side → Block | .mine => p.start | .theirs => p.start.turned

namespace Plan
private def cell? : Char → Option Cell
  | '#' => some .wall
  | '.' | 'P' => some (.floor none)
  | _ => none

def read (map : List String) : Reading Plan := do
  let chart ← Chart.read blockCols blockRows map
  let blocks ← chart.tiles cell?
  if let some b := (Spot.all : List Block).find? fun b => blocks[b] ≠ blocks[Block.turned b] then throw (.mark b.y b.x "半回転した所と、壁が合わない")
  return { blocks, start := ← chart.only 'P' "始まる所" }

def draw (map : List String) (readable : (read map).sound := by read_map) : Plan := (read map).get readable
end Plan

def atelier : Plan := .draw [
  "####################",
  "#..................#",
  "#..##..........##..#",
  "#..#............#..#",
  "#.......#..#.......#",
  "#.......#..#.......#",
  "#..#............#..#",
  "#..##..........##..#",
  "#P.................#",
  "####################"]

def Spot.block (s : Spot) : Block :=
  { x := ⟨s.x.val / cellsPerBlock, by have := s.x.isLt; simp only [cols, blockCols, cellsPerBlock] at *; omega⟩
    y := ⟨s.y.val / cellsPerBlock, by have := s.y.isLt; simp only [rows, blockRows, cellsPerBlock] at *; omega⟩ }

/-- 落ちたインク -/
structure Splat where
  /-- 陣営 -/
  side : Side
  /-- 落ちた所 -/
  center : Vec2
  /-- 広がり -/
  radius : Float

@[inline] def Splat.covers (s : Splat) (p : Vec2) : Bool := Vec2.dist2 p s.center < s.radius * s.radius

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
def Tally.get (t : Tally) : Side → Nat | .mine => t.mine | .theirs => t.theirs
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

def paint (c : Canvas) (splat : Splat) (unlessUnder : Array Splat := #[]) : Canvas :=
  let around : Vec2 := ⟨splat.radius, splat.radius⟩
  let first := c.cells.under (splat.center - around)
  let last := c.cells.under (splat.center + around)
  let { tileSize, tiles } := c.cells
  let middle (i : Nat) : Float := (i.fastFloat + 0.5) * tileSize
  ⟨{ tileSize, tiles := foldSpots first last tiles fun tiles s =>
      let p : Vec2 := ⟨middle s.x.val, middle s.y.val⟩
      if splat.covers p && !unlessUnder.any (·.covers p) then tiles.set s (tiles[s].coated splat.side) else tiles }⟩

def soak (c : Canvas) (splats : @& Array Splat) : Canvas :=
  let (mine, theirs) := splats.partition (·.side = .mine)
  theirs.foldl (·.paint · mine) (mine.foldl (·.paint · theirs) c)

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
