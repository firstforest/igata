import Igata.Spot
namespace Igata

inductive Flaw
  | mark (row column : Nat) (reason : String)
  | line (row : Nat) (reason : String)
  | whole (reason : String)

abbrev Reading (α : Type) := Except Flaw α

namespace Reading
def sound {α : Type} : Reading α → Bool | .ok _ => true | .error _ => false
def get {α : Type} : (r : Reading α) → r.sound = true → α | .ok a, _ => a
def flaw? {α : Type} : Reading α → Option Flaw | .ok _ => none | .error flaw => some flaw
end Reading

structure Chart (columns rows : Nat) where
  private mk ::
  private lines : List (List Char)
  private tall : lines.length = rows
  private wide : ∀ line ∈ lines, line.length = columns

namespace Chart
variable {α : Type} {columns rows : Nat}

def read (columns rows : Nat) (map : List String) : Reading (Chart columns rows) :=
  let lines := map.map String.toList
  if tall : lines.length = rows then
    if wide : ∀ line ∈ lines, line.length = columns then .ok ⟨lines, tall, wide⟩
    else
      let row := lines.findIdx (·.length ≠ columns)
      .error (.line row s!"{columns}文字で書く。いまは{((lines[row]?).map List.length).getD 0}文字")
  else .error (.whole s!"{rows}行で書く。いまは{lines.length}行")

private def cellsOfLine (cell : Char → Option α) (row : Nat) : Nat → (line : List Char) → Reading { cells : List α // cells.length = line.length }
  | _, [] => .ok ⟨[], rfl⟩
  | column, c :: line => match cell c with
    | none => .error (.mark row column s!"`{c}` という印は無い")
    | some a => (cellsOfLine cell row (column + 1) line).map fun ⟨rest, h⟩ => ⟨a :: rest, by simp [h]⟩

private def cellsOfLines (cell : Char → Option α) : Nat → (lines : List (List Char)) → (∀ line ∈ lines, line.length = columns) → Reading { cells : List α // cells.length = lines.length * columns }
  | _, [], _ => .ok ⟨[], by simp⟩
  | row, line :: lines, wide => do
    let ⟨first, h⟩ ← cellsOfLine cell row 0 line
    let ⟨rest, hs⟩ ← cellsOfLines cell (row + 1) lines fun line inside => wide line (.tail _ inside)
    return ⟨first ++ rest, by simp [h, hs, wide line (.head _), Nat.add_mul, Nat.add_comm]⟩

def cells (chart : Chart columns rows) (cell : Char → Option α) : Reading (Vector α (rows * columns)) :=
  (cellsOfLines cell 0 chart.lines chart.wide).map fun ⟨cells, h⟩ => ⟨cells.toArray, by simp [h, chart.tall]⟩

def tiles (chart : Chart columns rows) (tile : Char → Option α) : Reading (Tiles columns rows α) := (chart.cells tile).map .ofVector

def spots (chart : Chart columns rows) (mark : Char) : List (Spot columns rows) :=
  ((List.finRange rows).zip chart.lines).flatMap fun (y, line) =>
    ((List.finRange columns).zip line).filterMap fun (x, c) => if c = mark then some { x, y } else none

def only (chart : Chart columns rows) (mark : Char) (name : String) : Reading (Spot columns rows) :=
  match chart.spots mark with
  | [] => .error (.whole s!"{name}の印 `{mark}` が無い")
  | [spot] => .ok spot
  | _ :: spot :: _ => .error (.mark spot.y spot.x s!"{name}の印 `{mark}` が2つ以上ある")
end Chart
end Igata
