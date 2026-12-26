import Igata.Basic
namespace Igata

structure Color where
  rgb : UInt32
  alpha : Float := 1
deriving Repr, Inhabited
instance : OfNat Color n := ⟨{ rgb := UInt32.ofNat n }⟩
@[inline] def Color.fade (c : Color) (a : Float) : Color := { c with alpha := c.alpha * a }
def Color.mix (a b : Color) (t : Float) : Color :=
  let part (s : UInt32) : UInt32 :=
    let x := ((a.rgb >>> s) &&& 255).toFloat; let y := ((b.rgb >>> s) &&& 255).toFloat
    (x + (y - x) * t).toUInt32 <<< s
  { rgb := part 16 ||| part 8 ||| part 0, alpha := a.alpha + (b.alpha - a.alpha) * t }

abbrev Draw := StateM FloatArray

namespace Draw
def screenW : Float := 960
def screenH : Float := 540
def center : Vec2 := ⟨480, 270⟩

@[inline] private def put (kind x y w h rot round outline : Float) (c : Color) : Draw Unit := modify fun b =>
  ((((((((((b.push kind).push x).push y).push w).push h).push rot).push round).push outline).push c.rgb.toFloat).push c.alpha)

def clear (c : Color) : Draw Unit := put 4 0 0 0 0 0 0 0 c
def camera (focus : Vec2) (zoom : Float := 1) : Draw Unit := put 3 focus.x focus.y zoom 0 0 0 0 0
def screen : Draw Unit := camera center
def circle (p : Vec2) (r : Float) (c : Color) (outline : Float := 0) : Draw Unit := put 0 p.x p.y r r 0 r outline c
def box (p size : Vec2) (c : Color) (round : Float := 0) (rot : Float := 0) (outline : Float := 0) : Draw Unit :=
  put 0 p.x p.y (size.x / 2) (size.y / 2) rot round outline c
def rect (p size : Vec2) (c : Color) (round : Float := 0) : Draw Unit := box (p + size * (0.5 : Float)) size c round
def polygon (sides : Nat) (p : Vec2) (r : Float) (c : Color) (rot : Float := 0) (outline : Float := 0) : Draw Unit :=
  put 1 p.x p.y r r rot sides.fastFloat outline c
def segment (a b : Vec2) (width : Float) (c : Color) : Draw Unit :=
  let d := b - a
  box (Vec2.mix a b 0.5) ⟨d.len + width, width⟩ c (width / 2) d.angle

inductive Align | left | center | right
def text (s : String) (p : Vec2) (size : Float) (c : Color) (align : Align := .center) : Draw Unit := do
  let n := s.length
  put 2 p.x p.y size n.fastFloat (match align with | .left => 0 | .center => 1 | .right => 2) 0 0 c
  modify fun b => s.foldl (fun b ch => b.push ch.val.toFloat) b
  modify fun b => ((n + 9) / 10 * 10 - n).fold (fun _ _ b => b.push 0) b

def render (d : Draw Unit) : FloatArray := (d (.emptyWithCapacity 4096)).2
end Draw
end Igata
