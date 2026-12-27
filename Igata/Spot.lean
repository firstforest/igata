import Igata.Basic
namespace Igata

structure Spot (columns rows : Nat) where
  x : Fin columns
  y : Fin rows
deriving DecidableEq, Repr

namespace Spot
variable {columns rows : Nat}

def all : List (Spot columns rows) := (List.finRange rows).flatMap fun y => (List.finRange columns).map fun x => { x, y }

private def shifted {n : Nat} (i : Fin n) (d : Int) : Option (Fin n) :=
  if h : 0 ≤ i.val + d ∧ i.val + d < n then some ⟨(i.val + d).toNat, by omega⟩ else none
def beside (s : Spot columns rows) (dx dy : Int) : Option (Spot columns rows) := do return { x := ← shifted s.x dx, y := ← shifted s.y dy }

@[inline] private def index (s : Spot columns rows) : Fin (rows * columns) :=
  ⟨s.y.val * columns + s.x.val, by
    have := s.x.isLt
    have : (s.y.val + 1) * columns ≤ rows * columns := Nat.mul_le_mul_right _ s.y.isLt
    rw [Nat.add_mul] at this; omega⟩
end Spot

structure Tiles (columns rows : Nat) (α : Type) where
  private mk ::
  private items : Vector α (rows * columns)

namespace Tiles
variable {columns rows : Nat} {α β : Type}

def ofVector (items : Vector α (rows * columns)) : Tiles columns rows α := ⟨items⟩
def fill (a : α) : Tiles columns rows α := ⟨.replicate _ a⟩
def ofFn (f : Spot columns rows → α) : Tiles columns rows α := ⟨(Spot.all.map f).toArray, by simp [Spot.all, List.length_flatMap, List.map_const', List.sum_replicate_nat]⟩
def map (f : α → β) (t : Tiles columns rows α) : Tiles columns rows β := ⟨t.items.map f⟩

@[inline] protected def get (t : @& Tiles columns rows α) (s : Spot columns rows) : α := t.items[s.index]
@[inline] def set (t : Tiles columns rows α) (s : Spot columns rows) (a : α) : Tiles columns rows α := ⟨t.items.set s.index a⟩
instance : GetElem (Tiles columns rows α) (Spot columns rows) α fun _ _ => True := ⟨fun t s _ => t.get s⟩
instance [Repr α] : Repr (Tiles columns rows α) := ⟨fun t => reprPrec t.items⟩
end Tiles
end Igata
