import Igata.Trail
import Igata.Draw
namespace Igata

structure Span where
  low : Float
  high : Float

namespace Span
def none : Span := ⟨0, 0⟩
def pick (s : Span) : Rand Float := Rand.range s.low s.high
end Span

inductive Heading
  | around
  | toward (way : Vec2) (spread : Float)

def Heading.pick : Heading → Rand Float
  | .around => Rand.range 0 6.2832
  | .toward way spread => Rand.range (way.angle - spread) (way.angle + spread)

inductive Flight
  | level
  | tossed (height : Span) (airborne : Pos)
  | falling (rise : Span) (gravity : Float)

structure Grain where
  pos : Vec2
  size : Float
  angle : Float
  private luck : Float

def Grain.among (g : Grain) (first : α) (others : Array α) : α :=
  others[(g.luck * (others.size + 1).fastFloat).toUInt32.toNat]?.getD first

structure Spray (steps : Nat) where
  origin : Vec2
  count : Nat
  size : Span
  reach : Span
  look : Grain → Sketch Unit
  heading : Heading := .around
  flight : Flight := .level
  apart : Float := 0
  turn : Span := .none
  change : Change := .fade 1 0
  ease : Ease := .steady
  shortest : Nat := steps
  fits : shortest ≤ steps := by decide

namespace Spray
private def flown (flight : Flight) (luck : Float) (age life : Nat) : Float × Float :=
  let share (whole : Nat) : Float := min 1 (age.fastFloat / whole.fastFloat)
  let within (s : Span) : Float := s.low + (s.high - s.low) * luck
  match flight with
  | .level => (Ease.slowDown.bend (share life), 0)
  | .tossed height airborne => let t := share airborne.val; (t, 4 * within height * t * (1 - t))
  | .falling rise gravity => let t := age.fastFloat; (share life, within rise * t - gravity * t * t / 2)

private def grain (s : Spray steps) (age : Fin steps) : Rand (Sketch Unit) := do
  let life := s.shortest + ((← Rand.unit) * (steps - s.shortest + 1).fastFloat).toUInt32.toNat
  let start := s.origin + Vec2.polar (s.apart * (← Rand.unit).sqrt) (← Rand.range 0 6.2832)
  let way ← s.heading.pick
  let reach ← s.reach.pick
  let (along, height) := flown s.flight (← Rand.unit) age.val life
  let size ← s.size.pick
  let angle := (← Rand.range 0 6.2832) + (← s.turn.pick) * age.val.fastFloat
  let luck ← Rand.unit
  let pos := start + Vec2.polar (reach * along) way - ⟨0, height⟩
  return if age.val < life then Draw.posed ((s.change.over life s.ease).pose age.val) pos (s.look { pos, size, angle, luck }) else pure ()

private def draw (s : Spray steps) (age : Fin steps) (seed : UInt32) : Draw Unit := Draw.freehand do
  let mut rng : Rng := ⟨seed⟩
  for _ in [0:s.count] do
    let (one, next) := (s.grain age).run rng
    one
    rng := next
end Spray

def Trail.spray (t : @& Trail steps α) (sprays : α → List (Spray steps)) : Draw Unit := do
  let mut serial := t.gone
  for (a, age) in t do
    for (s, k) in (sprays a).zipIdx do s.draw age (serial * 0x9E3779B1 + k.toUInt32 * 0x85EBCA6B)
    serial := serial + 1
end Igata
