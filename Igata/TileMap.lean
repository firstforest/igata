import Igata.Spot
import Igata.Draw
namespace Igata

structure TileMap (columns rows : Nat) (α : Type) where
  tileSize : Float
  tiles : Tiles columns rows α

namespace TileMap
variable {columns rows : Nat} {α : Type}

instance : GetElem (TileMap columns rows α) (Spot columns rows) α fun _ _ => True := ⟨fun m s _ => m.tiles[s]⟩

def area (m : @& TileMap columns rows α) : Area := { corner := .zero, size := ⟨columns.fastFloat * m.tileSize, rows.fastFloat * m.tileSize⟩ }
def center (m : @& TileMap columns rows α) (s : Spot columns rows) : Vec2 := ⟨(s.x.val.fastFloat + 0.5) * m.tileSize, (s.y.val.fastFloat + 0.5) * m.tileSize⟩

variable [NeZero columns] [NeZero rows]

@[inline] private def nearest (n : Nat) [NeZero n] (v : Float) : Fin n := ⟨min v.toUInt32.toNat (n - 1), by have := NeZero.ne n; omega⟩
def under (m : @& TileMap columns rows α) (p : Vec2) : Spot columns rows := { x := nearest columns (p.x / m.tileSize), y := nearest rows (p.y / m.tileSize) }
def «at» (m : @& TileMap columns rows α) (p : Vec2) : α := m[m.under p]

@[inline] def draw (m : @& TileMap columns rows α) (seen : Area) (look : Spot columns rows → α → Draw Unit) : Draw Unit := do
  let margin : Vec2 := ⟨m.tileSize, m.tileSize⟩
  let first := m.under (seen.corner - margin)
  let last := m.under (seen.farCorner + margin)
  for hy : y in [first.y.val : last.y.val + 1] do
    for hx : x in [first.x.val : last.x.val + 1] do
      let s : Spot columns rows := ⟨⟨x, Nat.lt_of_lt_of_le hx.upper last.x.isLt⟩, ⟨y, Nat.lt_of_lt_of_le hy.upper last.y.isLt⟩⟩
      look s m[s]
end TileMap
end Igata
