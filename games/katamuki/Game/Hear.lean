import Game.Phase
namespace Game
open Igata Sound

def seconds (steps : Pos) : Float := steps.val.fastFloat / 60

def Slide.sound (s : Slide) : Sound :=
  let landing := match s.fate, s.piece with
    | .home, _ => arpeggio .sine [79, 84, 91] 0.05 0.22 0.16
    | .sinks, .ball _ => slide .sine 420 60 0.45 0.22
    | .sinks, .rock => slide .noise 700 60 0.3 0.2 ++ slide .sine 110 45 0.25 0.22
    | .rests, .ball _ => slide .triangle 320 180 0.05 0.12
    | .rests, .rock => slide .sine 120 60 0.09 0.2
  slide .noise 500 260 (seconds s.steps) 0.03 ++ landing.later (seconds s.steps)

def hear : Cue → Sound
  | .look => slide .triangle 700 760 0.04 0.06
  | .leave => arpeggio .triangle [72, 67] 0.05 0.09 0.08
  | .start => arpeggio .triangle [67, 72] 0.05 0.12 0.1
  | .undo => slide .triangle 420 560 0.07 0.08
  | .tilt _ slides => if slides.isEmpty then slide .sine 130 90 0.07 0.12 else slides.toList.flatMap Slide.sound
  | .cleared => arpeggio .triangle [72, 76, 79, 84] 0.08 0.3 0.16
  | .repaint => arpeggio .sine [76, 83] 0.04 0.1 0.08
  | .lost => arpeggio .triangle [60, 56, 53] 0.1 0.25 0.14

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
