import Igata.Color
namespace Igata

abbrev Knob (lo hi : Float) := { v : Float // lo ≤ v ∧ v ≤ hi }
@[inline] def Knob.nat (k : Knob lo hi) : Nat := k.val.toUInt64.toNat
instance : CoeOut (Knob lo hi) Float := ⟨Subtype.val⟩
def Knob.read (a : FloatArray) (i : Nat) : Option (Knob lo hi) :=
  let v := a.get! i
  if h : lo ≤ v ∧ v ≤ hi then some ⟨v, h⟩ else none

def Color.read (a : FloatArray) (i : Nat) : Option Color :=
  let v := a.get! i
  if 0 ≤ v ∧ v < 16777216 then some { rgb := v.toUInt32 } else none

end Igata
