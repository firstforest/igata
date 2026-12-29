import Igata.Crowd
namespace Igata

structure Trail (steps : Nat) (α : Type) where
  private mk ::
  private items : Array (α × Fin steps)
  gone : UInt32
deriving Repr

namespace Trail
variable {steps : Nat} {α : Type}

def empty : Trail steps α := ⟨#[], 0⟩
instance : Inhabited (Trail steps α) := ⟨empty⟩
def size (t : @& Trail steps α) : Nat := t.items.size
@[inline] instance [Monad m] : ForIn m (Trail steps α) (α × Fin steps) := ⟨fun t init f => forIn t.items init f⟩

def next [NeZero steps] (t : Trail steps α) (started : @& Array α) (atMost : Nat := t.size + started.size) : Trail steps α :=
  let going := if t.items.isEmpty then t.items else t.items.filterMap fun (a, age) => age.next?.map (a, ·)
  ⟨started.foldl (init := going) (stop := atMost - going.size) fun b a => b.push (a, 0), t.gone + (t.items.size - going.size).toUInt32⟩

def lit (t : @& Trail steps Nat) (names : @& Array Nat) : Crowd names (Option (Fin steps)) :=
  t.items.foldl (init := .fill names none) fun c (name, age) => match Ref.named? names name with
    | some r => c.set r (some age)
    | none => c
end Trail

structure Since (κ : Type) where
  private mk ::
  now : κ
  steps : Nat
deriving Repr

def Since.start (now : κ) : Since κ := ⟨now, 0⟩
def Since.next [BEq κ] (s : Since κ) (now : κ) : Since κ := if now == s.now then ⟨now, s.steps + 1⟩ else .start now
end Igata
