import Game.Side
namespace Game
open Igata

abbrev cols : Nat := 40
abbrev halfRows : Nat := 13
abbrev rows : Nat := 26
abbrev tileCount : Nat := cols * rows
def tileSize : Float := 36

/-- 升 -/
structure Tile where
  /-- 横 -/
  x : Fin cols
  /-- 縦 -/
  y : Fin rows
deriving DecidableEq

namespace Tile
@[inline] def index (t : Tile) : Fin tileCount :=
  ⟨t.y.val * cols + t.x.val, by have := t.x.isLt; have := t.y.isLt; simp only [tileCount, cols, rows] at *; omega⟩
def all : List Tile := (List.finRange rows).flatMap fun y => (List.finRange cols).map fun x => { x, y }
def turned (t : Tile) : Tile := { x := t.x.rev, y := t.y.rev }
def center (t : Tile) : Vec2 := ⟨(t.x.val.fastFloat + 0.5) * tileSize, (t.y.val.fastFloat + 0.5) * tileSize⟩

@[inline] private def nearest (n : Nat) (h : 0 < n) (v : Float) : Fin n := ⟨min (v / tileSize).toUInt32.toNat (n - 1), by omega⟩
@[inline] def under (p : Vec2) : Tile := { x := nearest cols (by decide) p.x, y := nearest rows (by decide) p.y }

private def shifted (i : Fin n) (d : Int) : Option (Fin n) :=
  if h : 0 ≤ i.val + d ∧ i.val + d < n then some ⟨(i.val + d).toNat, by omega⟩ else none
def beside (t : Tile) (dx dy : Int) : Option Tile := do return { x := ← shifted t.x dx, y := ← shifted t.y dy }
end Tile

def landSize : Vec2 := ⟨cols.fastFloat * tileSize, rows.fastFloat * tileSize⟩

/-- 升の地形 -/
inductive Ground
  /-- 草地 -/
  | grass
  /-- 岩 -/
  | rock
deriving DecidableEq

abbrev oresPerSide : Nat := 4

/-- 片側の地形。もう片側は、回して作る -/
structure HalfLand where
  /-- 升目 -/
  grounds : Vector Ground (cols * halfRows)
  /-- とりでの升 -/
  keep : Fin cols × Fin halfRows
  /-- 鉱石の升 -/
  ores : Vector (Fin cols × Fin halfRows) oresPerSide

namespace HalfLand
private def ground? : Char → Option Ground
  | '#' => some .rock
  | '.' | 'o' | 'K' => some .grass
  | _ => none

private def spots (map : List (List Char)) (mark : Char) : List (Fin cols × Fin halfRows) :=
  (List.finRange halfRows).flatMap fun y => (List.finRange cols).filterMap fun x =>
    if (map[y.val]?.bind (·[x.val]?)) = some mark then some (x, y) else none

def read (map : List String) : Option HalfLand := do
  let map := map.map String.toList
  guard (map.all (·.length = cols))
  let grounds ← map.flatten.mapM ground?
  let [keep] := spots map 'K' | none
  let ores := (spots map 'o').toArray
  if h : grounds.toArray.size = cols * halfRows ∧ ores.size = oresPerSide then
    some { grounds := ⟨grounds.toArray, h.1⟩, keep, ores := ⟨ores, h.2⟩ }
  else none

def draw (map : List String) (readable : (read map).isSome := by decide +kernel) : HalfLand := (read map).get readable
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

private def fromHalf (spot : Fin cols × Fin halfRows) : Tile := { x := spot.1, y := spot.2.castLE (by decide) }

def grounds : Vector Ground tileCount := .ofFn fun i =>
  let i := min i.val (tileCount - 1 - i.val)
  if h : i < cols * halfRows then half.grounds[i] else .rock

@[inline] def Tile.ground (t : Tile) : Ground := grounds[t.index]
@[inline] def Tile.isOpen (t : Tile) : Bool := t.ground = .grass

def keepTile : Side → Tile | .mine => (fromHalf half.keep).turned | .theirs => fromHalf half.keep
def keepPlace (side : Side) : Vec2 := (keepTile side).center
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
def tile (o : OreId) : Tile :=
  let t := fromHalf half.ores[o.number]
  match o.side with | .mine => t.turned | .theirs => t
def place (o : OreId) : Vec2 := o.tile.center
end OreId

def clearBetween (a b : Vec2) : Bool :=
  let n := (Vec2.dist a b / 12).toUInt32.toNat + 1
  go ((b - a) * (1 / n.fastFloat)) n
where
  go (stride : Vec2) : Nat → Bool
    | 0 => (Tile.under a).isOpen
    | k + 1 => (Tile.under (a + stride * (k + 1).fastFloat)).isOpen && go stride k

def slideAlongRocks (start goal : Vec2) : Vec2 :=
  let free (p : Vec2) := (Tile.under p).isOpen
  if free goal then goal
  else if free ⟨goal.x, start.y⟩ then ⟨goal.x, start.y⟩
  else if free ⟨start.x, goal.y⟩ then ⟨start.x, goal.y⟩
  else start
end Game
