import Igata.Basic
namespace Igata

namespace Draw
def screenW : Float := 960
def screenH : Float := 540
def center : Vec2 := ⟨480, 270⟩
end Draw

structure Area where
  corner : Vec2
  size : Vec2
deriving Repr, Inhabited

namespace Area
def screen : Area := { corner := .zero, size := ⟨Draw.screenW, Draw.screenH⟩ }
def farCorner (a : Area) : Vec2 := a.corner + a.size
def center (a : Area) : Vec2 := a.corner + a.size * (0.5 : Float)
def overlap (a b : Area) : Area :=
  let corner : Vec2 := ⟨max a.corner.x b.corner.x, max a.corner.y b.corner.y⟩
  { corner, size := ⟨max 0 (min a.farCorner.x b.farCorner.x - corner.x), max 0 (min a.farCorner.y b.farCorner.y - corner.y)⟩ }
end Area

structure Camera where
  focus : Vec2
  zoom : Float := 1
deriving Repr, Inhabited

structure Pull where
  rate : Float
  slack : Float := 0

def Pull.toward (p : Pull) (gap : Float) : Float :=
  if gap.abs > p.slack then (gap - (if gap > 0 then p.slack else -p.slack)) * p.rate else 0

namespace Camera
def screen : Camera := { focus := Draw.center }
def reach (c : Camera) : Vec2 := Draw.center * (1 / c.zoom)
def toWorld (c : Camera) (place : OnScreen) : Vec2 := c.focus + (place.vec - Draw.center) * (1 / c.zoom)
def toScreen (c : Camera) (inWorld : Vec2) : OnScreen := .of (Draw.center + (inWorld - c.focus) * c.zoom)
def sees (c : Camera) (p : Vec2) (margin : Float := 0) : Bool :=
  (p.x - c.focus.x).abs < c.reach.x + margin && (p.y - c.focus.y).abs < c.reach.y + margin

def shown (c : Camera) (window : Area := .screen) : Area :=
  { corner := c.focus + (window.corner - Draw.center) * (1 / c.zoom), size := window.size * (1 / c.zoom) }

private def clamped (before after corner size v : Float) : Float :=
  if size ≤ before + after then corner + size / 2 + (before - after) / 2 else max (corner + before) (min (corner + size - after) v)
def within (c : Camera) (land : Area) (window : Area := .screen) : Camera :=
  let before := (Draw.center - window.corner) * (1 / c.zoom)
  let after := (window.farCorner - Draw.center) * (1 / c.zoom)
  { c with focus := ⟨clamped before.x after.x land.corner.x land.size.x c.focus.x, clamped before.y after.y land.corner.y land.size.y c.focus.y⟩ }

def follow (c : Camera) (goal : Vec2) (x y : Pull) : Camera :=
  let gap := goal - c.focus
  { c with focus := c.focus + ⟨x.toward gap.x, y.toward gap.y⟩ }
end Camera
end Igata
