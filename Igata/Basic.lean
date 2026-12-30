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

instance : Listed Unit where
  all := #[()]
  complete _ := by simp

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

inductive Dir | left | right | up | down
deriving DecidableEq, Repr

instance : Listed Dir where
  all := #[.left, .right, .up, .down]
  complete d := by cases d <;> simp

namespace Dir
def place : Dir → Nat | .left => 0 | .right => 1 | .up => 2 | .down => 3
def vec : Dir → Vec2 | .left => ⟨-1, 0⟩ | .right => ⟨1, 0⟩ | .up => ⟨0, -1⟩ | .down => ⟨0, 1⟩
end Dir

inductive LeftRight | left | right
deriving DecidableEq, Repr

namespace LeftRight
def dir : LeftRight → Dir | .left => .left | .right => .right
def sign : LeftRight → Float | .left => -1 | .right => 1
def along (x : Float) : LeftRight := if x < 0 then .left else .right
def opposite : LeftRight → LeftRight | .left => .right | .right => .left
end LeftRight

inductive UiKey
  | move (dir : Dir)
  | accept

inductive Holding | began | going
deriving DecidableEq, Repr

structure OnScreen where
  x : Float
  y : Float
deriving Repr, Inhabited

namespace OnScreen
def of (v : Vec2) : OnScreen := ⟨v.x, v.y⟩
def vec (p : OnScreen) : Vec2 := ⟨p.x, p.y⟩
end OnScreen

inductive Aimed
  | began (place : OnScreen)
  | going (place : OnScreen)
deriving Repr

structure Input where
  held : UInt32
  fresh : UInt32
  pointer : OnScreen
  covered : Bool := false
deriving Repr, Inhabited

@[export igata_input] private def Input.make (held fresh : UInt32) (x y : Float) : Input := { held, fresh, pointer := ⟨x, y⟩ }

namespace Input
def touch : UInt32 := 1
def signal (place : Nat) : UInt32 := 2 <<< place.toUInt32
def fourWay (place : Nat) (dir : Dir) : UInt32 := signal (place + dir.place)
def firstOfActions : Nat := 5

def holds (i : Input) (bits : UInt32) : Bool := i.held &&& bits != 0
def starts (i : Input) (bits : UInt32) : Bool := i.fresh &&& bits != 0

def move (i : Input) (place : Nat) : Vec2 :=
  ((Listed.all : Array Dir).foldl (fun v dir => if i.holds (fourWay place dir) then v + dir.vec else v) Vec2.zero).unit
def across (i : Input) (place : Nat) : Option LeftRight :=
  match i.holds (fourWay place .left), i.holds (fourWay place .right) with
  | true, false => some .left
  | false, true => some .right
  | _, _ => none
def step (i : Input) (place : Nat) : Option Dir := (Listed.all : Array Dir).find? (i.starts <| fourWay place ·)
def press (i : Input) (place : Nat) : Bool := i.starts (signal place)
def hold (i : Input) (place : Nat) : Option Holding :=
  if i.starts (signal place) then some .began else if i.holds (signal place) then some .going else none
def aim (i : Input) (place : Nat) : Option Aimed :=
  if i.starts (signal place) && !i.covered then some (.began i.pointer)
  else if i.holds (signal place) then some (.going i.pointer)
  else none

def hover (i : Input) (place : Nat) : Option OnScreen := if i.holds (signal place) then some i.pointer else none

def bitsOf {α : Type} (bit : α → UInt32) (all : List α) : UInt32 := all.foldl (· ||| bit ·) 0

def clicked (pointer : OnScreen) : Input := { held := touch, fresh := touch, pointer }
end Input

def UiKey.bits : UiKey → UInt32
  | .move dir => Input.fourWay 0 dir
  | .accept => Input.signal 4

def Input.ui (keys : List UiKey) : Input :=
  let bits := bitsOf UiKey.bits keys
  { held := bits, fresh := bits, pointer := ⟨0, 0⟩ }

class Actions (action : outParam Type) where
  read : Input → action
  sameKeysAs : (ui : UInt32) → UInt32

def Input.without {action : Type} [Actions action] (i : Input) (keys : UInt32) : Input :=
  let used := i.fresh &&& (keys ||| Actions.sameKeysAs keys)
  { i with held := i.held &&& ~~~used, fresh := i.fresh &&& ~~~used, covered := i.covered || used &&& Input.touch != 0 }

class Shortcuts (press : outParam Type) where
  bits : press → UInt32
  key : press → String

class Holds (held : outParam Type) where
  bits : held → UInt32
  pointed : UInt32

def Input.withoutScreen {action : Type} [Actions action] (i : Input) : action := Actions.read i
end Igata
