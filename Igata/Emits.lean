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

@[always_inline, inline] def Grid.each {out item : Type} {names : Array Nat} [Gathers out item] (g : @& Grid names) (p : Vec2) (r : Float) (f : Ref names → Vec2 → Emits out Unit) : Emits out Unit :=
  ⟨fun o => ((), letI : Inhabited out := ⟨Gathers.blank⟩; g.foldNear p r o fun o r q => ((f r q).run o).2)⟩

@[always_inline, inline] def Crowd.each {out α : Type} {names : Array Nat} (c : @& Crowd names α) (f : Ref names → α → Emits out Unit) : Emits out Unit :=
  ⟨fun o => ((), c.foldRef o fun o r a => ((f r a).run o).2)⟩

end Igata
