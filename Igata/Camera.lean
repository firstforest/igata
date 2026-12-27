import Igata.Basic
namespace Igata

namespace Draw
def screenW : Float := 960
def screenH : Float := 540
def center : Vec2 := ⟨480, 270⟩
end Draw

structure Camera where
  focus : Vec2
  zoom : Float := 1
deriving Repr, Inhabited

namespace Camera
def reach (c : Camera) : Vec2 := Draw.center * (1 / c.zoom)
def toWorld (c : Camera) (onScreen : Vec2) : Vec2 := c.focus + (onScreen - Draw.center) * (1 / c.zoom)
def toScreen (c : Camera) (inWorld : Vec2) : Vec2 := Draw.center + (inWorld - c.focus) * c.zoom
def sees (c : Camera) (p : Vec2) (margin : Float := 0) : Bool :=
  (p.x - c.focus.x).abs < c.reach.x + margin && (p.y - c.focus.y).abs < c.reach.y + margin

private def clamped (reach corner size v : Float) : Float :=
  if size ≤ reach * 2 then corner + size / 2 else max (corner + reach) (min (corner + size - reach) v)
def within (c : Camera) (corner size : Vec2) : Camera :=
  { c with focus := ⟨clamped c.reach.x corner.x size.x c.focus.x, clamped c.reach.y corner.y size.y c.focus.y⟩ }
end Camera
end Igata
