import Igata
namespace Game
open Igata

abbrev cols : Nat := 8
abbrev rows : Nat := 6

/-- 向き -/
inductive Dir
  /-- 左 -/
  | left
  /-- 右 -/
  | right
  /-- 上 -/
  | up
  /-- 下 -/
  | down
deriving DecidableEq

instance : Listed Dir where
  all := #[.left, .right, .up, .down]
  complete d := by cases d <;> simp

/-- 升 -/
structure Spot where
  /-- 横 -/
  x : Fin cols
  /-- 縦 -/
  y : Fin rows
deriving DecidableEq

namespace Spot
def index (s : Spot) : Fin (cols * rows) := ⟨s.y.val * cols + s.x.val, by have := s.x.isLt; have := s.y.isLt; simp only [cols, rows] at *; omega⟩

def all : List Spot := (List.finRange rows).flatMap fun y => (List.finRange cols).map fun x => { x, y }

def ahead (s : Spot) : Dir → List Spot
  | .left => (List.finRange cols).filter (· < s.x) |>.reverse.map ({ s with x := · })
  | .right => (List.finRange cols).filter (s.x < ·) |>.map ({ s with x := · })
  | .up => (List.finRange rows).filter (· < s.y) |>.reverse.map ({ s with y := · })
  | .down => (List.finRange rows).filter (s.y < ·) |>.map ({ s with y := · })

def frontFirst : Dir → List Spot
  | .left | .up => all
  | .right | .down => all.reverse

def distance (a b : Spot) : Nat := (a.x.val - b.x.val) + (b.x.val - a.x.val) + (a.y.val - b.y.val) + (b.y.val - a.y.val)
end Spot

/-- 色 -/
inductive Tint
  /-- 青 -/
  | blue
  /-- 赤 -/
  | red
deriving DecidableEq

/-- 駒 -/
inductive Piece
  /-- 玉 -/
  | ball (tint : Tint)
  /-- 岩 -/
  | rock
deriving DecidableEq

def Piece.isBall : Piece → Bool | .ball _ => true | .rock => false

/-- 升の中身 -/
inductive Cell
  /-- 壁 -/
  | wall
  /-- 穴 -/
  | pit
  /-- 床 -/
  | floor (on : Option Piece)
  /-- 輪 -/
  | goal (tint : Tint) (on : Option { p : Piece // p ≠ .ball tint })

namespace Cell
def piece? : Cell → Option Piece
  | .wall | .pit => none
  | .floor on => on
  | .goal _ on => on.map (·.val)

def lift : Cell → Option (Piece × Cell)
  | .floor (some p) => some (p, .floor none)
  | .goal tint (some p) => some (p.val, .goal tint none)
  | _ => none

def read : Char → Option Cell
  | '#' => some .wall
  | 'x' => some .pit
  | '.' => some (.floor none)
  | 'a' => some (.floor (some (.ball .blue)))
  | 'b' => some (.floor (some (.ball .red)))
  | 'o' => some (.floor (some .rock))
  | 'A' => some (.goal .blue none)
  | 'B' => some (.goal .red none)
  | _ => none
end Cell

/-- 盤 -/
structure Board where
  /-- 升目 -/
  cells : Vector Cell (cols * rows)

namespace Board
def get (b : Board) (s : Spot) : Cell := b.cells[s.index]
def set (b : Board) (s : Spot) (c : Cell) : Board := { cells := b.cells.set s.index c }
def count (b : Board) (p : Cell → Bool) : Nat := b.cells.toList.countP p
def balls (b : Board) : Nat := b.count (·.piece?.any Piece.isBall)

def read (map : List String) : Option Board := do
  guard (map.all (·.length = cols))
  let cells ← (map.flatMap String.toList).mapM Cell.read
  if h : cells.toArray.size = cols * rows then some { cells := ⟨cells.toArray, h⟩ } else none
end Board

/-- 解きかけの盤 -/
structure Puzzle where
  /-- 盤 -/
  board : Board
  /-- 玉が残っている -/
  unsolved : 0 < board.balls

def Puzzle.of? (board : Board) : Option Puzzle := if h : 0 < board.balls then some ⟨board, h⟩ else none
def Puzzle.read (map : List String) : Option Puzzle := (Board.read map).bind Puzzle.of?
end Game
