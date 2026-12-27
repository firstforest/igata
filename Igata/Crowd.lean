import Igata.Basic
namespace Igata

structure Ref (names : Array Nat) where
  index : Nat
  isLt : index < names.size

instance : Repr (Ref names) := ⟨fun r _ => "→" ++ repr (names[r.index]'r.isLt)⟩

instance : BEq (Ref names) := ⟨fun a b => a.index == b.index⟩
@[inline] def Ref.isBefore (a b : Ref names) : Bool := a.index < b.index

@[inline] def Ref.name (r : Ref names) : Nat := names[r.index]'r.isLt

def Ref.named? (names : @& Array Nat) (name : Nat) : Option (Ref names) := go 0 names.size
where
  go (lo hi : Nat) : Option (Ref names) :=
    if h : lo < hi ∧ hi ≤ names.size then
      let mid := (lo + hi) / 2
      let found := names[mid]'(by omega)
      if found = name then some ⟨mid, by omega⟩
      else if found < name then go (mid + 1) hi else go lo mid
    else none
  termination_by hi - lo

structure Crowd (names : Array Nat) (α : Type) where
  items : Array α
  same : items.size = names.size

namespace Crowd
variable {names : Array Nat} {α β γ : Type}

instance [Repr α] : Repr (Crowd names α) := ⟨fun c _ => repr (names.zip c.items)⟩
instance [Inhabited α] : Inhabited (Crowd names α) := ⟨⟨Array.replicate names.size default, by simp⟩⟩

def empty : Crowd #[] α := ⟨#[], rfl⟩
def numbered (items : Array α) : Crowd (Array.range items.size) α := ⟨items, by simp⟩
@[inline] def filterMap (c : @& Crowd names α) (f : α → Option β) : Array β := c.items.filterMap f
@[inline] def any (c : @& Crowd names α) (p : α → Bool) : Bool := c.items.any p
@[inline] instance [Monad m] : ForIn m (Crowd names α) α := ⟨fun c init f => forIn c.items init f⟩
@[inline] def size (c : @& Crowd names α) : Nat := c.items.size
@[inline] def get (c : @& Crowd names α) (r : Ref names) : α := c.items[r.index]'(c.same.symm ▸ r.isLt)
@[inline] def set (c : Crowd names α) (r : Ref names) (a : α) : Crowd names α :=
  ⟨c.items.set r.index a (c.same.symm ▸ r.isLt), by simp [c.same]⟩
@[inline] def modify (c : Crowd names α) (r : Ref names) (f : α → α) : Crowd names α :=
  ⟨c.items.modify r.index f, by simp [c.same]⟩
@[inline] def fill (names : @& Array Nat) (a : α) : Crowd names α := ⟨Array.replicate names.size a, by simp⟩
@[inline] def map (c : Crowd names α) (f : α → β) : Crowd names β := ⟨c.items.map f, by simp [c.same]⟩
@[inline] def mapRef (c : Crowd names α) (f : Ref names → α → β) : Crowd names β :=
  ⟨c.items.mapFinIdx fun i a h => f ⟨i, c.same ▸ h⟩ a, by simp [c.same]⟩
@[specialize] def foldRef (c : @& Crowd names α) (init : β) (f : β → Ref names → α → β) : β := go 0 init
where
  @[specialize] go (i : Nat) (acc : β) : β :=
    if h : i < names.size then go (i + 1) (f acc ⟨i, h⟩ (c.get ⟨i, h⟩)) else acc
  termination_by names.size - i

@[specialize] def forEach [Monad m] (c : @& Crowd names α) (f : Ref names → α → m Unit) : m Unit := go 0
where
  @[specialize] go (i : Nat) : m Unit :=
    if h : i < names.size then do f ⟨i, h⟩ (c.get ⟨i, h⟩); go (i + 1) else pure ()
  termination_by names.size - i

abbrev Gone (r : Nat) : Prop := r = 0
def Follows (old new : Array Nat) (i r : Nat) : Prop := Gone r ∨ (0 < r ∧ new[r - 1]? = old[i]?)

theorem Follows.push {old new : Array Nat} {i r : Nat} (h : Follows old new i r) (hi : i < old.size) (v : Nat) :
    Follows old (new.push v) i r := by
  rcases h with h | ⟨h0, h⟩
  · exact .inl h
  · refine .inr ⟨h0, ?_⟩
    have : r - 1 < new.size := by
      rw [Array.getElem?_eq_getElem hi] at h
      exact (Array.getElem?_eq_some_iff.mp h).1
    rw [Array.getElem?_push_lt this, ← h, Array.getElem?_eq_getElem this]

structure Remap (old new : Array Nat) where
  table : Array Nat
  size : table.size = old.size
  ok : ∀ i (h : i < table.size), Follows old new i table[i]

@[inline] def Remap.follow {old new : Array Nat} (m : @& Remap old new) (r : Ref old) : Option { r' : Ref new // r'.name = r.name } :=
  let k := m.table[r.index]'(m.size.symm ▸ r.isLt)
  if h : k = 0 then none else
    have e2 := ((m.ok r.index (m.size.symm ▸ r.isLt)).resolve_left h).2
    have hk : k - 1 < new.size := by
      rw [Array.getElem?_eq_getElem r.isLt] at e2; exact (Array.getElem?_eq_some_iff.mp e2).1
    some ⟨⟨k - 1, hk⟩, by
      rw [Array.getElem?_eq_getElem r.isLt, Array.getElem?_eq_getElem hk] at e2
      simpa [Ref.name] using e2⟩

@[inline] def Remap.current {old new : Array Nat} (m : @& Remap old new) (r : Ref old) : Option (Ref new) := (m.follow r).map (·.val)

inductive Fate (α β : Type)
  | stay (a : α)
  | leave (b : β)

structure Sifting (old : Array Nat) (α β : Type) (i : Nat) where
  names : Array Nat
  kept : Crowd names α
  left : Array β
  table : Array Nat
  size : table.size = i
  ok : ∀ j (h : j < table.size), Follows old names j table[j]

structure Sifted (old : Array Nat) (α β : Type) where
  names : Array Nat
  kept : Crowd names α
  left : Array β
  remap : Remap old names

@[specialize] def sift.go {old : Array Nat} (c : @& Crowd old α) (f : Ref old → α → Fate β γ) (i : Nat)
    (s : Sifting old β γ i) (hi : i ≤ old.size) : Sifting old β γ old.size :=
  if h : i < old.size then
    let v := old[i]
    match f ⟨i, h⟩ (c.get ⟨i, h⟩) with
    | .stay a =>
      let { names, kept := ⟨items, same⟩, left, table, size, ok } := s
      go c f (i + 1) {
        names := names.push v, kept := ⟨items.push a, by simp [same]⟩, left
        table := table.push (names.push v).size
        size := by simp [size]
        ok := by
          intro j hj
          rw [Array.getElem_push]
          split
          · next hlt => exact (ok j hlt).push (by omega) _
          · next hge =>
            have : j = i := by simp at hj; omega
            subst this
            exact .inr ⟨by simp, by simp [h, v]⟩ } h
    | .leave b =>
      let { names, kept, left, table, size, ok } := s
      go c f (i + 1) {
        names, kept, left := left.push b, table := table.push 0
        size := by simp [size]
        ok := by
          intro j hj
          rw [Array.getElem_push]
          split
          · next hlt => exact ok j hlt
          · exact .inl rfl } h
  else (show i = old.size by omega) ▸ s
termination_by old.size - i

@[inline] def sift {old : Array Nat} (c : @& Crowd old α) (f : Ref old → α → Fate β γ) : Sifted old β γ :=
  let s := sift.go c f 0 {
    names := Array.emptyWithCapacity (old.size + 8), kept := ⟨Array.emptyWithCapacity (old.size + 8), by simp⟩, left := #[]
    table := Array.emptyWithCapacity old.size, size := by simp, ok := by intro j h; simp at h } (Nat.zero_le _)
  { names := s.names, kept := s.kept, left := s.left, remap := ⟨s.table, s.size, s.ok⟩ }

@[inline] def Sifted.join {old : Array Nat} (s : Sifted old α γ) (name : Nat) (a : α) : Sifted old α γ :=
  let { names, kept := ⟨items, same⟩, left, remap := ⟨table, size, ok⟩ } := s
  { names := names.push name, kept := ⟨items.push a, by simp [same]⟩, left
    remap := ⟨table, size, fun i h => (ok i h).push (size ▸ h) _⟩ }

@[specialize] def minBy? (c : @& Crowd names α) (cost : α → Option Float) : Option (Ref names) :=
  go 0 none 0
where
  @[specialize] go (i : Nat) (best : Option (Ref names)) (b : Float) : Option (Ref names) :=
    if h : i < names.size then
      match cost (c.get ⟨i, h⟩) with
      | none => go (i + 1) best b
      | some v => if best.isNone || v < b then go (i + 1) (some ⟨i, h⟩) v else go (i + 1) best b
    else best
  termination_by names.size - i
end Crowd
end Igata
