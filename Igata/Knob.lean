import Igata.Draw
/-! 範囲つきの調整値。宣言には `tuning`(Igata/Tuning.lean)を使う。 -/
namespace Igata

/-- `lo` 以上 `hi` 以下の数。 -/
abbrev Knob (lo hi : Float) := { v : Float // lo ≤ v ∧ v ≤ hi }
@[inline] def Knob.nat (k : Knob lo hi) : Nat := k.val.toUInt64.toNat
instance : CoeOut (Knob lo hi) Float := ⟨Subtype.val⟩
/-- 外から来た数を検査して入れる。範囲外なら `none`。 -/
def Knob.read (a : FloatArray) (i : Nat) : Option (Knob lo hi) :=
  let v := a.get! i
  if h : lo ≤ v ∧ v ≤ hi then some ⟨v, h⟩ else none

/-- 外から来た数を色にする。色でない数なら `none`。 -/
def Color.read (a : FloatArray) (i : Nat) : Option Color :=
  let v := a.get! i
  if 0 ≤ v ∧ v < 16777216 then some { rgb := v.toUInt32 } else none

end Igata
