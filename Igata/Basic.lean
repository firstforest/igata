@[inline] def Nat.fastFloat (n : Nat) : Float := n.toUInt32.toFloat
@[inline] def Fin.next? {n : Nat} (i : Fin n) : Option (Fin n) := if h : i.val + 1 < n then some ⟨i.val + 1, h⟩ else none

namespace Igata

abbrev Pos := { n : Nat // 0 < n }

namespace Pos
@[inline] def sub? (p : Pos) (d : Nat) : Option Pos :=
  if h : d < p.val then some ⟨p.val - d, by omega⟩ else none
@[inline] def of? (n : Nat) : Option Pos := if h : 0 < n then some ⟨n, h⟩ else none
@[inline] def pred? (p : Pos) : Option Pos := p.sub? 1
@[inline] def add (p : Pos) (d : Nat) : Pos := ⟨p.val + d, Nat.lt_of_lt_of_le p.property (Nat.le_add_right ..)⟩
@[inline] def heal (p : Pos) (d : Nat) (cap : Pos) : Pos :=
  ⟨min (p.val + d) cap.val, by have := p.property; have := cap.property; omega⟩
end Pos
instance : Inhabited Pos := ⟨⟨1, by decide⟩⟩
instance {n : Nat} : OfNat Pos (n + 1) := ⟨⟨n + 1, Nat.succ_pos n⟩⟩

structure Vec2 where
  x : Float
  y : Float
deriving Repr, Inhabited, BEq

namespace Vec2
@[inline] def zero : Vec2 := ⟨0, 0⟩
@[inline] protected def add (a b : Vec2) : Vec2 := ⟨a.x + b.x, a.y + b.y⟩
@[inline] protected def sub (a b : Vec2) : Vec2 := ⟨a.x - b.x, a.y - b.y⟩
@[inline] def scale (a : Vec2) (k : Float) : Vec2 := ⟨a.x * k, a.y * k⟩
instance : Add Vec2 := ⟨Vec2.add⟩
instance : Sub Vec2 := ⟨Vec2.sub⟩
instance : HMul Vec2 Float Vec2 := ⟨Vec2.scale⟩
@[inline] def len2 (a : Vec2) : Float := a.x * a.x + a.y * a.y
@[inline] def len (a : Vec2) : Float := a.len2.sqrt
@[inline] def dist2 (a b : Vec2) : Float := let x := a.x - b.x; let y := a.y - b.y; x * x + y * y
@[inline] def dist (a b : Vec2) : Float := (dist2 a b).sqrt
@[inline] def unit (a : Vec2) : Vec2 := let l := a.len; if l > 0.000001 then ⟨a.x / l, a.y / l⟩ else zero
@[inline] def polar (r angle : Float) : Vec2 := ⟨r * angle.cos, r * angle.sin⟩
@[inline] def angle (a : Vec2) : Float := Float.atan2 a.y a.x
@[inline] def toward (a goal : Vec2) (step : Float) : Vec2 :=
  let d := dist a goal; if d ≤ step then goal else a + (goal - a) * (step / d)
@[inline] def mix (a b : Vec2) (t : Float) : Vec2 := ⟨a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t⟩
end Vec2

structure Nudge where
  x : Int32
  y : Int32
deriving Repr, Inhabited, BEq

namespace Nudge
def zero : Nudge := ⟨0, 0⟩
@[inline] def of (v : Vec2) : Nudge := ⟨(v.x * 256).toInt32, (v.y * 256).toInt32⟩
@[inline] def vec (n : Nudge) : Vec2 := ⟨n.x.toFloat / 256, n.y.toFloat / 256⟩
@[inline] def fade (n : Nudge) : Nudge := ⟨n.x * 4 / 5, n.y * 4 / 5⟩
instance : Add Nudge := ⟨fun a b => ⟨a.x + b.x, a.y + b.y⟩⟩
theorem add_comm (a b : Nudge) : a + b = b + a := by
  show Nudge.mk _ _ = Nudge.mk _ _; rw [Int32.add_comm a.x, Int32.add_comm a.y]
theorem add_assoc (a b c : Nudge) : a + b + c = a + (b + c) := by
  show Nudge.mk (a.x + b.x + c.x) (a.y + b.y + c.y) = Nudge.mk (a.x + (b.x + c.x)) (a.y + (b.y + c.y))
  rw [Int32.add_assoc, Int32.add_assoc]
end Nudge

class Listed (α : Type) where
  all : Array α
  complete : ∀ a, a ∈ all

structure Rng where
  state : UInt32
deriving Repr, Inhabited

abbrev Rand := StateM Rng

namespace Rand
def bits : Rand UInt32 := modifyGet fun ⟨s⟩ =>
  let s := s + 0x6D2B79F5
  let t := (s ^^^ (s >>> 15)) * (s ||| 1)
  let t := t ^^^ (t + (t ^^^ (t >>> 7)) * (t ||| 61))
  (t ^^^ (t >>> 14), ⟨s⟩)
def unit : Rand Float := do return (← bits).toFloat / 4294967296.0
def range (lo hi : Float) : Rand Float := do return lo + (hi - lo) * (← unit)
def below (n : Nat) (h : 0 < n := by decide) : Rand (Fin n) := do return ⟨(← bits).toNat % n, Nat.mod_lt _ h⟩
def chance (p : Float) : Rand Bool := do return (← unit) < p
end Rand

inductive Button
  | left | right | up | down | fire | confirm | one | two | three | click
deriving Repr, BEq

structure Input where
  held : UInt32
  fresh : UInt32
  pointer : Vec2
deriving Repr, Inhabited

@[export igata_input] private def Input.make (held fresh : UInt32) (x y : Float) : Input := { held, fresh, pointer := ⟨x, y⟩ }

namespace Button
def mask : Button → UInt32
  | .left => 1 | .right => 2 | .up => 4 | .down => 8 | .fire => 16
  | .confirm => 32 | .one => 64 | .two => 128 | .three => 256 | .click => 512
end Button

namespace Input
def isDown (i : Input) (b : Button) : Bool := i.held &&& b.mask != 0
def pressed (i : Input) (b : Button) : Bool := i.fresh &&& b.mask != 0
def direction (i : Input) : Vec2 :=
  let axis (neg pos : Button) : Float := (if i.isDown pos then 1 else 0) - (if i.isDown neg then 1 else 0)
  Vec2.unit ⟨axis .left .right, axis .up .down⟩
end Input
end Igata
