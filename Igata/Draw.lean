import Igata.Color
namespace Igata

structure Pose where
  shift : Vec2 := .zero
  scale : Float := 1
  alpha : Float := 1
deriving Repr, Inhabited

namespace Pose
def still : Pose := {}
def unseen : Pose := { alpha := 0 }
instance : Append Pose := ⟨fun a b => { shift := a.shift + b.shift, scale := a.scale * b.scale, alpha := a.alpha * b.alpha }⟩
def hidden (p : Pose) : Bool := p.alpha ≤ 0 || p.scale ≤ 0
@[inline] def apply (pose : Pose) (pivot p : Vec2) : Vec2 := pivot + (p - pivot) * pose.scale + pose.shift
end Pose

inductive Ease | steady | speedUp | slowDown

def Ease.bend : Ease → Float → Float
  | .steady, t => t
  | .speedUp, t => t * t
  | .slowDown, t => 1 - (1 - t) * (1 - t)

structure Change where
  private mk ::
  private reached : Float → Pose

structure Motion where
  private mk ::
  private seen : Nat → Pose

namespace Change
def slide (start goal : Vec2) : Change := ⟨fun t => { shift := Vec2.mix start goal t }⟩
def grow (start goal : Float) : Change := ⟨fun t => { scale := start + (goal - start) * t }⟩
def fade (start goal : Float) : Change := ⟨fun t => { alpha := start + (goal - start) * t }⟩
instance : Append Change := ⟨fun a b => ⟨fun t => a.reached t ++ b.reached t⟩⟩

def over (c : Change) (steps : Nat) (ease : Ease := .steady) : Motion :=
  { seen := fun age => c.reached (if age < steps then ease.bend (age.fastFloat / steps.fastFloat) else 1) }
def during (c : Change) (age : Fin n) (ease : Ease := .steady) : Pose := c.reached (ease.bend (age.val.fastFloat / n.fastFloat))
end Change

namespace Motion
def after (m : Motion) (steps : Nat) : Motion := { seen := fun age => m.seen (age - steps) }
instance : Append Motion := ⟨fun a b => { seen := fun age => a.seen age ++ b.seen age }⟩
def pose (m : Motion) (age : Nat) : Pose := m.seen age
end Motion

abbrev Draw := StateM FloatArray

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

namespace Draw

@[inline] private def put (kind x y w h rot round outline : Float) (c : Color) : Draw Unit := modify fun b =>
  ((((((((((b.push kind).push x).push y).push w).push h).push rot).push round).push outline).push c.rgb.toFloat).push c.alpha)

def clear (c : Color) : Draw Unit := put 4 0 0 0 0 0 0 0 c
def camera (c : Camera) : Draw Unit := put 3 c.focus.x c.focus.y c.zoom 0 0 0 0 0
def screen : Draw Unit := camera { focus := center }
def pressArea (p size : Vec2) : Draw Unit := put 5 p.x p.y (size.x / 2) (size.y / 2) 0 0 0 0
def circle (p : Vec2) (r : Float) (c : Color) (outline : Float := 0) : Draw Unit := put 0 p.x p.y r r 0 r outline c
def box (p size : Vec2) (c : Color) (round : Float := 0) (rot : Float := 0) (outline : Float := 0) : Draw Unit :=
  put 0 p.x p.y (size.x / 2) (size.y / 2) rot round outline c
def rect (p size : Vec2) (c : Color) (round : Float := 0) : Draw Unit := box (p + size * (0.5 : Float)) size c round
def polygon (sides : Nat) (p : Vec2) (r : Float) (c : Color) (rot : Float := 0) (outline : Float := 0) : Draw Unit :=
  put 1 p.x p.y r r rot sides.fastFloat outline c
def segment (a b : Vec2) (width : Float) (c : Color) : Draw Unit :=
  let d := b - a
  box (Vec2.mix a b 0.5) ⟨d.len + width, width⟩ c (width / 2) d.angle

private def paddedTo10 (n : Nat) : Nat := (n + 9) / 10 * 10

private def repose (pose : Pose) (pivot : Vec2) (stop i : Nat) (b : FloatArray) : FloatArray :=
  if i < stop then
    let kind := b.get! i
    let glyphs := if kind == 2 then paddedTo10 (b.get! (i + 4)).toUInt32.toNat else 0
    let next := i + 10 + glyphs
    if kind == 3 || kind == 4 || kind == 5 then repose pose pivot stop next b else
      let scaled (b : FloatArray) (k : Nat) : FloatArray := b.set! (i + k) (b.get! (i + k) * pose.scale)
      let p := pose.apply pivot ⟨b.get! (i + 1), b.get! (i + 2)⟩
      let b := scaled ((b.set! (i + 1) p.x).set! (i + 2) p.y) 3
      let b := if kind == 2 then b else scaled (scaled b 4) 7
      let b := if kind == 0 then scaled b 6 else b
      repose pose pivot stop next (b.set! (i + 9) (b.get! (i + 9) * pose.alpha))
  else b
termination_by stop - i

def posed (pose : Pose) (pivot : Vec2) (d : Draw Unit) : Draw Unit := do
  unless pose.hidden do
    let start := (← get).size
    d
    modify fun b => repose pose pivot b.size start b

inductive Align | left | center | right
def text (s : String) (p : Vec2) (size : Float) (c : Color) (align : Align := .center) : Draw Unit := do
  let n := s.length
  put 2 p.x p.y size n.fastFloat (match align with | .left => 0 | .center => 1 | .right => 2) 0 0 c
  modify fun b => s.foldl (fun b ch => b.push ch.val.toFloat) b
  modify fun b => (paddedTo10 n - n).fold (fun _ _ b => b.push 0) b

def render (d : Draw Unit) : FloatArray := (d (.emptyWithCapacity 4096)).2
end Draw
end Igata
