import Game.Course
import Game.Traits
namespace Game
open Igata

/-- てんとう虫 -/
structure Ladybug has Located where
  /-- 向き -/
  facing : LeftRight

/-- バッタ -/
machine Hopper where
  /-- 溜めている -/
  state Crouching has Located, Timed where
    /-- 向き -/
    facing : LeftRight
  /-- 跳んでいる -/
  state Leaping has Located where
    /-- 向き -/
    facing : LeftRight
    /-- 落ちる速さ -/
    speed : Float
  /-- 現れる -/
  entry appear (pos : Vec2) (left : Pos) : Crouching := { pos, left, facing := .left }
  transition crouch (c : Crouching) (hop : Float) : /-- 溜める -/ Crouching | /-- 跳び出す -/ Leaping :=
    match c.tick with
    | some c => .crouching c
    | none => .leaping { pos := c.pos, facing := c.facing, speed := -hop }
  /-- 飛ぶ -/
  transition fly (l : Leaping) (pos : Vec2) (speed : Float) : Leaping := { l with pos, speed }
  /-- 着地して向き直る -/
  transition land (l : Leaping) (pos : Vec2) (left : Pos) : Crouching drops speed := { pos, left, facing := l.facing.opposite }

/-- 虫 -/
inductive Bug
  /-- てんとう虫 -/
  | ladybug (ladybug : Ladybug)
  /-- バッタ -/
  | hopper (hopper : Hopper)

namespace Bug
def half : Vec2 := ⟨14, 12⟩

def pos : Bug → Vec2
  | .ladybug l => l.pos
  | .hopper (.crouching c) => c.pos
  | .hopper (.leaping l) => l.pos

def facing : Bug → LeftRight
  | .ladybug l => l.facing
  | .hopper (.crouching c) => c.facing
  | .hopper (.leaping l) => l.facing

def appear (species : Species) (spot : Spot) : Bug :=
  let pos := spot.center + ⟨0, tile / 2 - half.y⟩
  match species with
  | .ladybug => .ladybug { pos, facing := .left }
  | .hopper => .hopper (.crouching (.appear pos 40))
end Bug
end Game
