import Game.Phase
import Game.Tuning
namespace Game
open Igata

/-- 演出 -/
structure Effects where
  /-- 見ている所 -/
  eye : Camera := { focus := .zero }
  /-- 踏み切りと着地 -/
  stretch : Trail 14 Float := .empty
  /-- 土ぼこり -/
  dust : Trail 18 Vec2 := .empty
  /-- つぶれた虫 -/
  squashed : Trail 24 Squashed := .empty
  /-- 集めたしずく -/
  gathered : Trail 22 Spot := .empty
  /-- 咲いた花 -/
  blooms : Trail 40 Spot := .empty
  /-- 気絶したカエル -/
  fainted : Trail 90 Vec2 := .empty

def Cue.stretch : Cue → Array Float | .jump _ | .spring _ => #[1] | .land _ => #[-1] | .squash _ => #[0.6] | _ => #[]
def Cue.dust : Cue → Array Vec2 | .jump foot | .land foot | .spring foot => #[foot] | _ => #[]
def Cue.squashed : Cue → Array Squashed | .squash bugs => bugs.toArray | _ => #[]
def Cue.gathered : Cue → Array Spot | .gather drops => drops.toArray | _ => #[]
def Cue.blooms : Cue → Array Spot | .bloom bud => #[bud] | _ => #[]
def Cue.fainted : Cue → Array Vec2 | .faint pos => #[pos] | _ => #[]
def Cue.replacesView : Cue → Bool | .start | .revive => true | _ => false

variable [Tuning]

def Trip.gaze (t : Trip) : Vec2 := t.frog.pos + ⟨t.frog.facing.sign * 130, -20⟩

def Trip.eyeAt (t : Trip) (focus : Vec2) : Camera := Camera.within { focus, zoom } { corner := .zero, size := t.field.size }

def Trip.chasedBy (t : Trip) (eye : Camera) : Camera :=
  let steady : Pull := { rate := follow.val }
  eye.follow t.gaze (x := steady) (y := if t.frog matches .standing _ then steady else { rate := 0.4, slack := 70 })

def Effects.next (e : Effects) (after : @& Phase) (cues : @& Array Cue) : Effects :=
  match after.trip? with
  | none => {}
  | some trip =>
    if cues.any Cue.replacesView then { eye := trip.eyeAt trip.gaze } else
      { eye := trip.eyeAt (trip.chasedBy e.eye).focus
        stretch := e.stretch.next (cues.flatMap Cue.stretch)
        dust := e.dust.next (cues.flatMap Cue.dust)
        squashed := e.squashed.next (cues.flatMap Cue.squashed)
        gathered := e.gathered.next (cues.flatMap Cue.gathered)
        blooms := e.blooms.next (cues.flatMap Cue.blooms)
        fainted := e.fainted.next (cues.flatMap Cue.fainted) }
end Game
