import Game.Side
namespace Game
open Igata

abbrev cols : Nat := 40
abbrev halfRows : Nat := 13
abbrev rows : Nat := 26

/-- 升 -/
abbrev Spot := Igata.Spot cols rows

/-- 升の地形 -/
inductive Ground
  /-- 草地 -/
  | grass
  /-- 岩 -/
  | rock
deriving DecidableEq

def Ground.isOpen : Ground → Bool | .grass => true | .rock => false

abbrev oresPerSide : Nat := 4

abbrev HalfSpot := Igata.Spot cols halfRows

/-- 片側の地形。もう片側は、回して作る -/
structure HalfLand where
  /-- 升目 -/
  grounds : Tiles cols halfRows Ground
  /-- とりでの升 -/
  keep : HalfSpot
  /-- 鉱石の升 -/
  ores : Vector HalfSpot oresPerSide

namespace HalfLand
private def ground? : Char → Option Ground
  | '#' => some .rock
  | '.' | 'o' | 'K' => some .grass
  | _ => none

def read (map : List String) : Reading HalfLand := do
  let chart ← Chart.read cols halfRows map
  let grounds ← chart.tiles ground?
  let keep ← chart.only 'K' "とりで"
  let ores := (chart.spots 'o').toArray
  if h : ores.size = oresPerSide then return { grounds, keep, ores := ⟨ores, h⟩ }
  else throw (.whole s!"鉱石の印 `o` は{oresPerSide}つ書く。いまは{ores.size}つ")

def draw (map : List String) (readable : (read map).sound := by read_map) : HalfLand := (read map).get readable
end HalfLand

def half : HalfLand := .draw [
  "########################################",
  "#o.........##..............##..........#",
  "#o..........#..............#...........#",
  "#...K...................o..............#",
  "#.......................o....##........#",
  "#...........##..............####.......#",
  "#.........####...............##........#",
  "#..........##....####..................#",
  "###..............####.............######",
  "#.............................#####....#",
  "#.......###...........##...............#",
  "#......####..........####..............#",
  "#.......##............##...............#"]

def HalfSpot.theirs (s : HalfSpot) : Spot := { x := s.x, y := s.y.castLE (by decide) }
def HalfSpot.mine (s : HalfSpot) : Spot := { x := s.x.rev, y := s.y.rev.natAdd halfRows }
def HalfSpot.on (s : HalfSpot) : Side → Spot | .mine => s.mine | .theirs => s.theirs

def Spot.half (s : Spot) : HalfSpot :=
  if h : s.y.val < halfRows then { x := s.x, y := ⟨s.y, h⟩ }
  else { x := s.x.rev, y := ⟨s.y.rev, by have := s.y.isLt; simp only [Fin.val_rev, rows, halfRows] at *; omega⟩ }

def land : TileMap cols rows Ground := { tileSize := 36, tiles := .ofFn fun (s : Spot) => half.grounds[s.half] }

def keepPlace (side : Side) : Vec2 := land.center (half.keep.on side)
def keepRadius : Float := 44

/-- 鉱石 -/
structure OreId where
  /-- どちら側か -/
  side : Side
  /-- 番号 -/
  number : Fin oresPerSide
deriving DecidableEq

namespace OreId
def all : List OreId := [Side.mine, .theirs].flatMap fun side => (List.finRange oresPerSide).map fun number => { side, number }
def place (o : OreId) : Vec2 := land.center (half.ores[o.number].on o.side)
end OreId

def clearBetween (a b : Vec2) : Bool :=
  let n := (Vec2.dist a b / 12).toUInt32.toNat + 1
  go ((b - a) * (1 / n.fastFloat)) n
where
  go (stride : Vec2) : Nat → Bool
    | 0 => (land.at a).isOpen
    | k + 1 => (land.at (a + stride * (k + 1).fastFloat)).isOpen && go stride k

def slideAlongRocks (start goal : Vec2) : Vec2 :=
  let free (p : Vec2) := (land.at p).isOpen
  if free goal then goal
  else if free ⟨goal.x, start.y⟩ then ⟨goal.x, start.y⟩
  else if free ⟨start.x, goal.y⟩ then ⟨start.x, goal.y⟩
  else start
end Game
