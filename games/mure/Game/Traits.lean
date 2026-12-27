import Igata
namespace Game
open Igata

/-- 受ける物 -/
structure Hit where
  /-- 威力 -/
  power : Nat := 0
  /-- 毒の長さ(0は毒なし) -/
  venom : Nat := 0
  /-- 凍らせる -/
  chill : Bool := false
  /-- 炎の長さ(0は炎なし) -/
  fire : Nat := 0
  /-- 治す量 -/
  mend : Nat := 0
  /-- 押し飛ばす -/
  push : Nudge := .zero
deriving Inhabited

def Hit.none : Hit := {}
def Hit.join (a b : Hit) : Hit := {
  power := a.power + b.power, venom := max a.venom b.venom, chill := a.chill || b.chill
  fire := max a.fire b.fire, mend := a.mend + b.mend, push := a.push + b.push }

theorem Hit.join_comm (a b : Hit) : a.join b = b.join a := by
  simp [join, Nat.add_comm, Nat.max_comm, Bool.or_comm, Nudge.add_comm]
theorem Hit.join_assoc (a b c : Hit) : (a.join b).join c = a.join (b.join c) := by
  simp [join, Nat.add_assoc, Nat.max_assoc, Bool.or_assoc, Nudge.add_assoc]

instance : Std.Commutative Hit.join := ⟨Hit.join_comm⟩
instance : Std.Associative Hit.join := ⟨Hit.join_assoc⟩

/-- 体力 -/
structure Health where
  /-- いまの体力 -/
  now : Pos
  /-- 上限 -/
  max : Pos
  /-- 上限を超えない -/
  le : now.val ≤ max.val

namespace Health
def full (max : Pos) : Health := ⟨max, max, Nat.le_refl _⟩
def endure (h : Health) (pain mend : Nat) : Option Health :=
  if lt : pain < h.now.val + mend then
    some ⟨⟨min (h.now.val + mend - pain) h.max.val, by have := h.max.property; omega⟩, h.max, by simp; omega⟩
  else none
def heal (h : Health) (d : Nat) : Health := ⟨h.now.heal d h.max, h.max, by simp [Pos.heal]; omega⟩
end Health

/-- 体力を持つ -/
trait Living where
  /-- 体力 -/
  health : Health
  /-- 傷と手当てを受ける -/
  action endure (s : Self) (pain : Nat) (mend : Nat) : Option Self := (s.health.endure pain mend).map fun health => { health }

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

/-- 燃える -/
trait Burnable where
  /-- 炎の残り -/
  burn : Option Pos
  /-- 燃えているか -/
  action burning (s : Self) : Bool := s.burn.isSome
  /-- いまの炎から受ける傷 -/
  action scorch (s : Self) (clock : Nat) : Nat := if s.burn.isSome && clock % 15 == 0 then 1 else 0
  /-- 炎を1ステップ進める -/
  action ignite (s : Self) (fire : Nat) : Self := { burn := Pos.of? (max fire ((s.burn.map (·.val - 1)).getD 0)) }

/-- 押し飛ばされる -/
trait Pushable where
  /-- 飛ばされる勢い -/
  drift : Nudge
  /-- 勢いのまま流れる分 -/
  action carried (s : Self) : Vec2 := s.drift.vec
  /-- 勢いを1ステップ進める -/
  action shove (s : Self) (push : Nudge) : Self := { drift := s.drift.fade + push }

/-- 一撃を受けられる物 -/
class abbrev Victim (α : Type) := Living α, Poisonable α, Freezable α, Burnable α, Pushable α

/-- 耐えて残った物。倒れたら無い -/
@[inline] def withstand [Victim α] (a : α) (hit : Hit) (clock : Nat) : Option α :=
  (Living.endure a (hit.power + Poisonable.sting a clock + Burnable.scorch a clock) hit.mend).map fun a =>
    Pushable.shove (Burnable.ignite (Freezable.freeze (Poisonable.sicken a hit.venom) hit.chill) hit.fire) hit.push
end Game
