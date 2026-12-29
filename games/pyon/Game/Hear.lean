import Game.Phase
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .look => slide .triangle 620 680 0.04 0.06
  | .leave => arpeggio .triangle [72, 67] 0.05 0.09 0.08
  | .start => arpeggio .triangle [60, 64, 67, 72] 0.06 0.14 0.12
  | .revive => arpeggio .sine [60, 67] 0.06 0.12 0.1
  | .jump _ => slide .square 260 620 0.12 0.05
  | .land _ => slide .sine 150 80 0.06 0.12
  | .spring _ => slide .sine 180 900 0.24 0.18
  | .squash _ => slide .square 420 90 0.1 0.09 ++ slide .noise 900 200 0.08 0.1
  | .gather _ => arpeggio .sine [81, 93] 0.05 0.14 0.13
  | .bloom _ => arpeggio .triangle [67, 71, 74, 79] 0.06 0.2 0.12
  | .faint _ => arpeggio .triangle [64, 60, 55, 48] 0.08 0.2 0.15
  | .arrive => arpeggio .triangle [72, 76, 79, 84, 88] 0.09 0.35 0.16 ++ slide .noise 900 200 0.4 0.1

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
