import Game.Round
namespace Game
open Igata

/-- 着弾の輪 -/
structure Ring where
  /-- 真ん中 -/
  center : Vec2
  /-- 大きさ -/
  radius : Float

/-- 演出 -/
structure Effects where
  /-- 着弾の輪 -/
  rings : Trail 14 Ring := .empty
  /-- 波紋 -/
  ripples : Trail 26 (Side × Vec2) := .empty
  /-- はじけた跡 -/
  bursts : Trail 34 (Side × Vec2) := .empty
  /-- 浴びた光 -/
  smears : Trail 5 Side := .empty
  /-- 撃った反動 -/
  kick : Trail 4 Side := .empty

def Cue.rings : Cue → Array Ring | .splat splats => splats.map fun s => { center := s.center, radius := s.radius } | _ => #[]
def Cue.ripples : Cue → Array (Side × Vec2) | .ripple side place => #[(side, place)] | _ => #[]
def Cue.bursts : Cue → Array (Side × Vec2) | .burst side place => #[(side, place)] | _ => #[]
def Cue.smears : Cue → Array Side | .smeared side => #[side] | _ => #[]
def Cue.kicks : Cue → Array Side | .shoot side => #[side] | _ => #[]

def Effects.next (e : Effects) (cues : @& Array Cue) : Effects :=
  { rings := e.rings.next (cues.flatMap Cue.rings), ripples := e.ripples.next (cues.flatMap Cue.ripples)
    bursts := e.bursts.next (cues.flatMap Cue.bursts), smears := e.smears.next (cues.flatMap Cue.smears), kick := e.kick.next (cues.flatMap Cue.kicks) }
end Game
