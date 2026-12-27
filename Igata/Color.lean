import Igata.Basic
namespace Igata

structure Color where
  private mk ::
  private place : Nat
  private strength : Float
deriving Repr, Inhabited

namespace Color
def ofRole (place : Nat) : Color := ⟨place, 1⟩
def fade (c : Color) (a : Float) : Color := { c with strength := c.strength * a }
@[inline] def role (c : Color) : Float := c.place.toFloat
@[inline] def alpha (c : Color) : Float := c.strength
end Color

class Themed (α : Type) where
  place : α → Nat
end Igata
