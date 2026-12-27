import Igata
namespace Game
open Igata

def tile : Float := 40

/-- 左右 -/
inductive Side
  /-- 左 -/
  | left
  /-- 右 -/
  | right
deriving DecidableEq

namespace Side
def sign : Side → Float | .left => -1 | .right => 1
def opposite : Side → Side | .left => .right | .right => .left
def of? (x : Float) : Option Side := if x > 0 then some .right else if x < 0 then some .left else none
end Side

/-- 升の中身 -/
inductive Tile
  /-- 空き -/
  | air
  /-- 土 -/
  | soil
  /-- 下から抜けられる枝 -/
  | branch
  /-- いばら -/
  | thorn
  /-- はねるきのこ -/
  | mushroom
deriving DecidableEq

def Tile.blocks : Tile → Bool | .soil | .mushroom => true | .air | .branch | .thorn => false

/-- 升 -/
structure Spot where
  /-- 横 -/
  x : Nat
  /-- 縦 -/
  y : Nat
deriving DecidableEq

def Spot.center (s : Spot) : Vec2 := ⟨(s.x.fastFloat + 0.5) * tile, (s.y.fastFloat + 0.5) * tile⟩

/-- 動く向き -/
inductive Axis
  /-- 横 -/
  | across
  /-- 縦 -/
  | down
deriving DecidableEq

/-- 動く葉 -/
structure Lift where
  /-- 端の升 -/
  start : Spot
  /-- 動く向き -/
  axis : Axis
  /-- 動く長さ(升) -/
  span : Pos
deriving DecidableEq

namespace Lift
def halfWidth : Float := tile

def pos (l : Lift) (clock : Nat) : Vec2 :=
  let length := l.span.val.fastFloat * tile
  let way := (1 - (clock.fastFloat * 4 / length).cos) / 2 * length
  let start : Vec2 := ⟨l.start.x.fastFloat * tile + halfWidth, l.start.y.fastFloat * tile⟩
  match l.axis with
  | .across => start + ⟨way, 0⟩
  | .down => start + ⟨0, way⟩

def carry (l : Lift) (clock : Nat) : Vec2 := l.pos clock - l.pos (clock - 1)
end Lift

/-- 地形 -/
structure Field where
  /-- 横の升 -/
  width : Pos
  /-- 縦の升 -/
  height : Pos
  /-- 升目 -/
  tiles : Vector Tile (height.val * width.val)
  /-- 動く葉 -/
  lifts : List Lift

/-- 立っている物 -/
inductive Footing
  /-- 地面 -/
  | ground
  /-- 動く葉 -/
  | lift (lift : Lift)

inductive Perch
  | stand (on : Footing) (top : Float)
  | spring (top : Float)

def Perch.top : Perch → Float | .stand _ top | .spring top => top

structure Slid where
  x : Float
  blocked : Bool

def cellFrom (low : Float) : Int := (low / tile).floor.toInt64.toInt
def cellUpTo (high : Float) : Int := (high / tile).ceil.toInt64.toInt - 1
def edge (cell : Int) : Float := cell.toInt64.toFloat * tile

def cells (low high : Float) : List Int :=
  let first := cellFrom low
  (List.range (cellUpTo high + 1 - first).toNat).map fun i => first + Int.ofNat i

namespace Field
def tileAt (f : Field) (x y : Int) : Tile :=
  if h : x.toNat < f.width.val ∧ y.toNat < f.height.val ∧ 0 ≤ x ∧ 0 ≤ y then
    f.tiles[y.toNat * f.width.val + x.toNat]'(by
      have : (y.toNat + 1) * f.width.val ≤ f.height.val * f.width.val := Nat.mul_le_mul_right _ h.2.1
      rw [Nat.add_mul] at this; omega)
  else if x < 0 || f.width.val ≤ x.toNat then .soil else .air

def size (f : Field) : Vec2 := ⟨f.width.val.fastFloat * tile, f.height.val.fastFloat * tile⟩

def under (f : Field) (half pos : Vec2) (p : Tile → Bool) : Bool :=
  (cells (pos.y - half.y) (pos.y + half.y)).any fun y => (cells (pos.x - half.x) (pos.x + half.x)).any fun x => p (f.tileAt x y)

def buried (f : Field) (half pos : Vec2) : Bool := f.under half pos Tile.blocks

def slide (f : Field) (half pos : Vec2) (dx : Float) : Slid :=
  let x := pos.x + dx
  let wall (cell : Int) : Bool := (cells (pos.y - half.y) (pos.y + half.y)).any fun y => (f.tileAt cell y).blocks
  let right := cellUpTo (x + half.x)
  let left := cellFrom (x - half.x)
  if dx > 0 && wall right then { x := edge right - half.x, blocked := true }
  else if dx < 0 && wall left then { x := edge (left + 1) + half.x, blocked := true }
  else { x, blocked := false }

def ceiling? (f : Field) (half pos : Vec2) (dy : Float) : Option Float :=
  let row := cellFrom (pos.y - half.y + dy)
  if (cells (pos.x - half.x) (pos.x + half.x)).any fun x => (f.tileAt x row).blocks then some (edge (row + 1)) else none

def tilePerch? (f : Field) (half pos : Vec2) (dy : Float) : Option Perch :=
  let bottom := pos.y + half.y
  let row := cellUpTo (bottom + dy)
  let below := (cells (pos.x - half.x) (pos.x + half.x)).map (f.tileAt · row)
  let middle := f.tileAt (cellFrom pos.x) row
  if bottom > edge row then none
  else if middle = .mushroom || !below.any (· matches .soil | .branch) && below.contains .mushroom then some (.spring (edge row))
  else if below.any (· matches .soil | .branch) then some (.stand .ground (edge row))
  else none

def liftPerch? (f : Field) (clock : Nat) (half pos : Vec2) (dy : Float) : Option Perch :=
  let bottom := pos.y + half.y
  f.lifts.findSome? fun l =>
    let now := l.pos clock
    let before := l.pos (clock - 1)
    if (pos.x - now.x).abs < half.x + Lift.halfWidth && bottom ≤ max now.y before.y && now.y ≤ bottom + dy
    then some (.stand (.lift l) now.y) else none

def perch? (f : Field) (clock : Nat) (half pos : Vec2) (dy : Float) : Option Perch :=
  match f.tilePerch? half pos dy, f.liftPerch? clock half pos dy with
  | some a, some b => some (if a.top ≤ b.top then a else b)
  | a, b => a <|> b
end Field
end Game
