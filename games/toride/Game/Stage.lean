import Game.Rival
namespace Game
open Igata

/-- 命じた後 -/
structure Commanded where
  battle : Battle
  said : Array Cue

/-- 駒がしようとすること -/
inductive Intent (foes : Array Nat)
  | stay
  | walk (goal : Vec2)
  | arrive
  | attack (mark : Mark foes)

structure Plans (names : Names) where
  grids : Both fun side => Grid (names.get side)
  intents : Both fun side => Crowd (names.get side) (Intent (names.get side.other))

structure Wound (names : Names) where
  /-- 受ける軍 -/
  side : Side
  /-- 受ける相手 -/
  mark : Mark (names.get side)
  /-- 傷の大きさ -/
  power : Nat

/-- 動いた後の様子 -/
structure Scene (names : Names) where
  /-- 軍 -/
  armies : Both fun side => Army (names.get side) (names.get side.other)
  /-- 飛んでいる矢 -/
  shots : Both fun side => Array (Shot (names.get side.other))
  /-- 着いた矢 -/
  landed : Array (Wound names)
  /-- 振った剣 -/
  swings : Array (Wound names)
  /-- できた駒 -/
  born : Both fun _ => Option Kind
  /-- 納めた量 -/
  income : Nat
  /-- 射たか -/
  fired : Bool

structure Blows (names : Names) where
  private mk ::
  units : Both fun side => Crowd (names.get side) Nat
  keeps : Both fun _ => Nat

@[inline] def Blows.add (b : Blows names) (w : Wound names) : Blows names :=
  match w.mark with
  | .unit r => { b with units := b.units.modify w.side (·.modify r (· + w.power)) }
  | .keep => { b with keeps := b.keeps.modify w.side (· + w.power) }

theorem Crowd.add_comm_at (c : Crowd names Nat) (r r' : Ref names) (p q : Nat) :
    (c.modify r (· + p)).modify r' (· + q) = (c.modify r' (· + q)).modify r (· + p) := by
  rcases c with ⟨items, _⟩
  simp only [Crowd.modify]
  congr 1
  apply Array.ext (by simp)
  intro i _ _
  simp only [Array.getElem_modify]
  split <;> split <;> omega

instance : Gathers (Blows names) (Wound names) where
  blank := { units := .of fun _ => .fill _ 0, keeps := .of fun _ => 0 }
  add := Blows.add
  anyOrder := by
    rintro ⟨units, keeps⟩ ⟨_ | _, _ | _, p⟩ ⟨_ | _, _ | _, q⟩ <;>
      simp [Blows.add, Both.modify, Crowd.add_comm_at, Nat.add_right_comm]

@[always_inline, inline] def wound (w : Wound names) : Emits (Blows names) Unit := emit w

structure Toll (names : Names) where
  units : Both fun side => Crowd.Sifted (names.get side) (Troop (names.get side.other)) Fallen
  keeps : Both fun _ => Option Keep
  hurt : Both fun _ => Array Nat
  hurtKeeps : Array Side

structure Settled where
  battle : Battle
end Game
