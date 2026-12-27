import Igata.Basic
namespace Igata

structure Color where
  rgb : UInt32
  alpha : Float := 1
deriving Repr, Inhabited
instance : OfNat Color n := ⟨{ rgb := UInt32.ofNat n }⟩
def Color.ofRole (place : Nat) : Color := { rgb := 0x1000000 + .ofNat place }
@[inline] def Color.fade (c : Color) (a : Float) : Color := { c with alpha := c.alpha * a }
def Color.mix (a b : Color) (t : Float) : Color :=
  let part (s : UInt32) : UInt32 :=
    let x := ((a.rgb >>> s) &&& 255).toFloat; let y := ((b.rgb >>> s) &&& 255).toFloat
    (x + (y - x) * t).toUInt32 <<< s
  { rgb := part 16 ||| part 8 ||| part 0, alpha := a.alpha + (b.alpha - a.alpha) * t }
end Igata
