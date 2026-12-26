import Igata
namespace Game
open Igata

/-- 一撃の中身 -/
structure Hit where
  /-- 威力 -/
  power : Nat
  /-- 毒の長さ(0は毒なし) -/
  venom : Nat
  /-- 凍らせる -/
  chill : Bool
deriving Inhabited

def Hit.none : Hit := ⟨0, 0, false⟩
def Hit.join (a b : Hit) : Hit := ⟨a.power + b.power, max a.venom b.venom, a.chill || b.chill⟩

theorem Hit.join_comm (a b : Hit) : a.join b = b.join a := by
  simp [join, Nat.add_comm, Nat.max_comm, Bool.or_comm]
theorem Hit.join_assoc (a b c : Hit) : (a.join b).join c = a.join (b.join c) := by
  simp [join, Nat.add_assoc, Nat.max_assoc, Bool.or_assoc]

/-- 毒を受ける -/
trait Poisonable where
  /-- 毒の残り -/
  poison : Option Pos
  /-- 毒に冒されているか -/
  action poisoned (s : Self) : Bool := s.poison.isSome
  /-- いまの毒から受ける傷 -/
  action sting (s : Self) (clock : Nat) : Nat := if s.poison.isSome && clock % 20 == 0 then 1 else 0
  /-- 毒を1ステップ進める -/
  action sicken (s : Self) (venom : Nat) : Self := { poison := Pos.of? (max venom ((s.poison.map (·.val - 1)).getD 0)) }

/-- 凍る -/
trait Freezable where
  /-- 凍結の残り -/
  frost : Option Pos
  /-- 凍っているか -/
  action frozen (s : Self) : Bool := s.frost.isSome
  /-- 凍っている間の速さ -/
  action slowed (s : Self) (speed : Float) : Float := speed * (if s.frost.isSome then 0.25 else 1)
  /-- 凍結を1ステップ進める -/
  action freeze (s : Self) (chill : Bool) : Self := { frost := if chill then some 45 else s.frost.bind (·.pred?) }

@[inline] def pain [Poisonable α] (a : α) (hit : Hit) (clock : Nat) : Nat := hit.power + Poisonable.sting a clock
@[inline] def afflict [Poisonable α] [Freezable α] (a : α) (hit : Hit) : α :=
  Freezable.freeze (Poisonable.sicken a hit.venom) hit.chill
end Game
