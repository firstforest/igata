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

theorem Hit.join_comm (a b : Hit) : a.join b = b.join a := by simp [join, Nat.add_comm, Nudge.add_comm]
theorem Hit.join_assoc (a b c : Hit) : (a.join b).join c = a.join (b.join c) := by simp [join, Nat.add_assoc, Nudge.add_assoc]
theorem Hit.join_right_comm (a b c : Hit) : (a.join b).join c = (a.join c).join b := by
  rw [join_assoc, join_comm b c, ← join_assoc]

def _root_.Igata.Vec2.turned (a : Vec2) (angle : Float) : Vec2 :=
  ⟨a.x * angle.cos - a.y * angle.sin, a.x * angle.sin + a.y * angle.cos⟩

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
def healed (h : Health) (gain : Nat) : Health :=
  ⟨⟨min (h.now.val + gain) h.max.val, by have := h.now.property; have := h.max.property; omega⟩, h.max, Nat.min_le_right _ _⟩
def weak (h : Health) : Prop := h.now.val * 2 ≤ h.max.val
instance (h : Health) : Decidable h.weak := inferInstanceAs (Decidable (_ ≤ _))
def share (h : Health) : Float := h.now.val.fastFloat / h.max.val.fastFloat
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
