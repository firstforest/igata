import Igata.Grid
namespace Igata

class Gathers (out : Type) (item : outParam Type) where
  blank : out
  add : out → item → out
  anyOrder : ∀ o a b, add (add o a) b = add (add o b) a

structure Emits (out : Type) (α : Type) where
  private mk ::
  private run : out → α × out

namespace Emits
variable {out item α β : Type}

@[always_inline] instance : Monad (Emits out) where
  pure a := ⟨fun o => (a, o)⟩
  bind x f := ⟨fun o => let (a, o) := x.run o; (f a).run o⟩

@[always_inline, inline] def gather [Gathers out item] (x : Emits out Unit) : out := (x.run Gathers.blank).2
end Emits

@[always_inline, inline] def emit {out item : Type} [Gathers out item] (a : item) : Emits out Unit := ⟨fun o => ((), Gathers.add o a)⟩

structure Each (α : Type) where
  fold : {β : Type} → [Inhabited β] → β → (β → α → β) → β

@[always_inline, inline] def Each.isEmpty {α : Type} (xs : Each α) : Bool := xs.fold true fun _ _ => false

@[always_inline] instance {out α : Type} [Gathers out item] : ForIn (Emits out) (Each α) α where
  forIn xs init f := ⟨fun o =>
    letI : Inhabited out := ⟨Gathers.blank⟩
    letI := Inhabited.mk init
    let (s, o) := xs.fold (ForInStep.yield init, o) fun (s, o) a =>
      match s with
      | .done b => (.done b, o)
      | .yield b => (f a b).run o
    (s.value, o)⟩

@[always_inline, inline] def Grid.within {names : Array Nat} (g : Grid names) (r : Float) (center : Vec2) : Each (Ref names) :=
  ⟨fun init f => g.foldNear center r init fun acc foe _ => f acc foe⟩

@[always_inline, inline] def Crowd.entries {α : Type} {names : Array Nat} (c : Crowd names α) : Each (Ref names × α) :=
  ⟨fun init f => c.foldRef init fun acc r a => f acc (r, a)⟩
end Igata
