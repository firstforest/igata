import Igata
/-! 種類をまたぐ規則。ここに書いた毒や凍結は、`has` で性質を持たせたどの種類にも、同じように効く。 -/
namespace Game
open Igata

/-- 一撃の中身 -/
structure Hit where
  /-- 威力 -/
  power : Nat
  /-- 毒を与える -/
  venom : Bool
  /-- 凍らせる -/
  chill : Bool
deriving Inhabited

def Hit.none : Hit := ⟨0, false, false⟩
def Hit.join (a b : Hit) : Hit := ⟨a.power + b.power, a.venom || b.venom, a.chill || b.chill⟩

/-- 毒を受ける -/
trait Poisonable where
  /-- 毒の残り -/
  poison : Option Pos
  /-- 毒に冒されているか -/
  action poisoned (s : Self) : Bool := s.poison.isSome
  /-- いまの毒から受ける傷。20ステップに1回 -/
  action sting (s : Self) (clock : Nat) : Nat := if s.poison.isSome && clock % 20 == 0 then 1 else 0
  /-- 毒を1ステップ進める。新しく受けたら、残りは最大に戻る -/
  action sicken (s : Self) (venom : Bool) : Self := { poison := if venom then some 180 else s.poison.bind (·.pred?) }

/-- 凍る -/
trait Freezable where
  /-- 凍結の残り -/
  frost : Option Pos
  /-- 凍っているか -/
  action frozen (s : Self) : Bool := s.frost.isSome
  /-- 凍っている間の速さ -/
  action slowed (s : Self) (speed : Float) : Float := speed * (if s.frost.isSome then 0.25 else 1)
  /-- 凍結を1ステップ進める。新しく受けたら、残りは最大に戻る -/
  action freeze (s : Self) (chill : Bool) : Self := { frost := if chill then some 45 else s.frost.bind (·.pred?) }

/-- 一撃と毒から受ける傷の合計 -/
@[inline] def pain [Poisonable α] (a : α) (hit : Hit) (clock : Nat) : Nat := hit.power + Poisonable.sting a clock
/-- 一撃に付いた毒と氷を受け、すでに受けている分は1ステップ進める。 -/
@[inline] def afflict [Poisonable α] [Freezable α] (a : α) (hit : Hit) : α :=
  Freezable.freeze (Poisonable.sicken a hit.venom) hit.chill
end Game
