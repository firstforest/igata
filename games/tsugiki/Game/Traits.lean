import Igata
namespace Game
open Igata

/-- 受ける物 -/
structure Hit where
  /-- 威力 -/
  power : Nat := 0
  /-- 押し飛ばす -/
  push : Nudge := .zero
deriving Inhabited

def Hit.none : Hit := {}
def Hit.join (a b : Hit) : Hit := { power := a.power + b.power, push := a.push + b.push }

theorem Hit.join_right_comm (a b c : Hit) : (a.join b).join c = (a.join c).join b := by
  simp [join, Nat.add_assoc, Nudge.add_assoc, Nat.add_comm b.power, Nudge.add_comm b.push]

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
def endure (h : Health) (pain : Nat) : Option Health :=
  if lt : pain < h.now.val then some ⟨⟨h.now.val - pain, by omega⟩, h.max, by have := h.le; simp; omega⟩ else none
def grow (h : Health) (d : Nat) : Health := ⟨h.now.add d, h.max.add d, by have := h.le; simp [Pos.add]; omega⟩
end Health

/-- 体力を持つ -/
trait Living where
  /-- 体力 -/
  health : Health
  /-- 傷を受ける -/
  action endure (s : Self) (pain : Nat) : Option Self := (s.health.endure pain).map fun health => { health }

/-- 押し飛ばされる -/
trait Pushable where
  /-- 飛ばされる勢い -/
  drift : Nudge
  /-- 勢いのまま流れる分 -/
  action carried (s : Self) : Vec2 := s.drift.vec
  /-- 勢いを1ステップ進める -/
  action shove (s : Self) (push : Nudge) : Self := { drift := s.drift.fade + push }

/-- 一撃を受けられる物 -/
class abbrev Victim (α : Type) := Living α, Pushable α

/-- 耐えて残った物。倒れたら無い -/
@[inline] def withstand [Victim α] (a : α) (hit : Hit) : Option α :=
  (Living.endure a hit.power).map fun a => Pushable.shove a hit.push
end Game
