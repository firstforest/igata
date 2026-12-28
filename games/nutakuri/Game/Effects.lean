import Game.Round
namespace Game
open Igata

/-- 演出 -/
structure Effects where
  /-- はねたインク -/
  splashes : Trail 14 Splat := .empty
  /-- 波紋 -/
  ripples : Trail 26 Vec2 := .empty
  /-- 撃った反動 -/
  kick : Trail 4 Unit := .empty

def Cue.splats : Cue → Array Splat | .splat splats => splats | _ => #[]
def Cue.ripples : Cue → Array Vec2 | .ripple place => #[place] | _ => #[]
def Cue.kicks : Cue → Array Unit | .shoot => #[()] | _ => #[]

def Effects.next (e : Effects) (cues : @& Array Cue) : Effects :=
  { splashes := e.splashes.next (cues.flatMap Cue.splats), ripples := e.ripples.next (cues.flatMap Cue.ripples), kick := e.kick.next (cues.flatMap Cue.kicks) }
end Game
