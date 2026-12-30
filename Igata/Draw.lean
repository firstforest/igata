import Igata.Color
import Igata.Camera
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

structure Stand where
  pos : Vec2
  facing : LeftRight := .right
  scale : Float := 1
  stretch : Float := 1
  turn : Float := 0
  flash : Option Color := none

inductive Origin | shapes | declared

def Drawing (_ : Origin) (α : Type) : Type := StateM FloatArray α
@[always_inline] instance : Monad (Drawing origin) := inferInstanceAs (Monad (StateM FloatArray))
@[always_inline] private instance : MonadStateOf FloatArray (Drawing origin) := inferInstanceAs (MonadStateOf FloatArray (StateM FloatArray))

abbrev Sketch := Drawing .shapes
abbrev Draw := Drawing .declared

namespace Draw
variable {origin : Origin}

@[inline] def freehand (s : Sketch Unit) : Draw Unit := s

@[inline] private def cell (kind x y w h rot round outline role alpha : Float) : Drawing origin Unit := modify fun b =>
  ((((((((((b.push kind).push x).push y).push w).push h).push rot).push round).push outline).push role).push alpha)
@[inline] private def put (kind x y w h rot round outline : Float) (c : Color) : Drawing origin Unit := cell kind x y w h rot round outline c.role c.alpha
@[inline] private def tell (kind x y w h : Float) : Drawing origin Unit := cell kind x y w h 0 0 0 0 0

def clear (c : Color) : Draw Unit := put 4 0 0 0 0 0 0 0 c
def through (c : Camera) (inWorld : Draw Unit) : Draw Unit := do
  tell 3 c.focus.x c.focus.y c.zoom 0
  inWorld
  tell 6 0 0 0 0
private def wear (theme : Nat) : Draw Unit := tell 7 theme.toFloat 0 0 0
def pressArea (p size : Vec2) : Draw Unit := tell 5 p.x p.y (size.x / 2) (size.y / 2)
def circle (p : Vec2) (r : Float) (c : Color) (outline : Float := 0) : Sketch Unit := put 0 p.x p.y r r 0 r outline c
def box (p size : Vec2) (c : Color) (round : Float := 0) (rot : Float := 0) (outline : Float := 0) : Sketch Unit :=
  put 0 p.x p.y (size.x / 2) (size.y / 2) rot round outline c
def rect (p size : Vec2) (c : Color) (round : Float := 0) : Sketch Unit := box (p + size * (0.5 : Float)) size c round
def polygon (sides : Nat) (p : Vec2) (r : Float) (c : Color) (rot : Float := 0) (outline : Float := 0) : Sketch Unit :=
  put 1 p.x p.y r r rot sides.fastFloat outline c
def segment (a b : Vec2) (width : Float) (c : Color) : Sketch Unit :=
  let d := b - a
  box (Vec2.mix a b 0.5) ⟨d.len + width, width⟩ c (width / 2) d.angle

private def paddedTo10 (n : Nat) : Nat := (n + 9) / 10 * 10

private def repose (pose : Pose) (pivot : Vec2) (stop i : Nat) (b : FloatArray) : FloatArray :=
  if i < stop then
    let kind := b.get! i
    let glyphs := if kind == 2 then paddedTo10 (b.get! (i + 4)).toUInt32.toNat else 0
    let next := i + 10 + glyphs
    let isPicture := kind == 8
    if kind ≥ 3 && !isPicture then repose pose pivot stop next b else
      let scaled (b : FloatArray) (k : Nat) : FloatArray := b.set! (i + k) (b.get! (i + k) * pose.scale)
      let p := pose.apply pivot ⟨b.get! (i + 1), b.get! (i + 2)⟩
      let b := scaled ((b.set! (i + 1) p.x).set! (i + 2) p.y) 3
      let b := if kind == 2 || isPicture then b else scaled (scaled b 4) 7
      let b := if kind == 0 then scaled b 6 else b
      repose pose pivot stop next (b.set! (i + 9) (min 1 (b.get! (i + 9) * pose.alpha)))
  else b
termination_by stop - i

def posed (pose : Pose) (pivot : Vec2) (d : Drawing origin Unit) : Drawing origin Unit := do
  unless pose.hidden do
    let start := (← get).size
    d
    modify fun b => repose pose pivot b.size start b

inductive Align | left | center | right
def text (s : String) (p : Vec2) (size : Float) (c : Color) (align : Align := .center) : Drawing origin Unit := do
  let n := s.length
  put 2 p.x p.y size n.fastFloat (match align with | .left => 0 | .center => 1 | .right => 2) 0 0 c
  modify fun b => s.foldl (fun b ch => b.push ch.val.toFloat) b
  modify fun b => (paddedTo10 n - n).fold (fun _ _ b => b.push 0) b

private def pictured (place : Nat) (s : Stand) (shapes : Sketch Unit) : Draw Unit := do
  if s.stretch > 0 then
    let across := match s.facing with | .left => -s.stretch | .right => s.stretch
    let start := (← get).size
    let (role, alpha) := match s.flash with | some c => (c.role, c.alpha) | none => (-1, 1)
    cell 8 s.pos.x s.pos.y s.scale across s.turn place.toFloat 0 role alpha
    freehand shapes
    modify fun b => b.set! (start + 7) (b.size - start - 10).toFloat

def renderIn [Themed α] (theme : α) (d : Draw Unit) : FloatArray := ((do wear (Themed.place theme); d : Draw Unit) (.emptyWithCapacity 4096)).2
end Draw

structure Picture (α : Type) where
  private mk ::
  private place : Nat
  private shapes : α → Vec2 → Sketch Unit

namespace Picture
def drawnBy (place : Nat) (shapes : α → Vec2 → Sketch Unit) : Picture α := ⟨place, shapes⟩
def draw (p : Picture α) (s : Stand) (a : α) : Draw Unit := Draw.pictured p.place s (p.shapes a s.pos)
def sample (p : Picture α) (usual : α) : Draw Unit := p.draw { pos := .zero } usual
def gallery (samples : List (Draw Unit)) : FloatArray := ((samples.forM id : Draw Unit) .empty).2
end Picture

attribute [irreducible] Drawing
end Igata
