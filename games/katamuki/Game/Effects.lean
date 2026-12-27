import Game.Phase
namespace Game
open Igata

/-- 演出 -/
structure Effects where
  /-- 転がっている駒 -/
  slides : Trail 120 Slide := .empty
  /-- かたむいた盤 -/
  sway : Trail 16 Dir := .empty

def Cue.slides : Cue → Array Slide | .tilt _ slides => slides | _ => #[]
def Cue.tilted : Cue → Array Dir | .tilt dir _ => #[dir] | _ => #[]
def Cue.replacesBoard : Cue → Bool | .start | .undo | .leave => true | _ => false

def restartedBy (trail : Trail steps α) [NeZero steps] (started : Array α) : Trail steps α :=
  (if started.isEmpty then trail else .empty).next started

def Effects.next (e : Effects) (cues : @& Array Cue) : Effects :=
  if cues.any Cue.replacesBoard then {} else
    { slides := restartedBy e.slides (cues.flatMap Cue.slides), sway := restartedBy e.sway (cues.flatMap Cue.tilted) }
end Game
