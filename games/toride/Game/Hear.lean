import Game.Phase
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .start => arpeggio .triangle [60, 67, 72] 0.08 0.22 0.14
  | .choose => slide .triangle 620 700 0.04 0.07
  | .queued => arpeggio .triangle [67, 71] 0.05 0.09 0.09
  | .refused => slide .square 150 120 0.09 0.05
  | .order _ => slide .triangle 440 330 0.07 0.1
  | .shoot => slide .noise 2600 900 0.05 0.04
  | .wound .. => slide .noise 1400 500 0.05 0.05
  | .keepHurt _ => slide .sine 110 60 0.12 0.12
  | .fallen _ => slide .triangle 260 90 0.16 0.09
  | .income => slide .sine 980 1240 0.05 0.04
  | .born => arpeggio .triangle [72, 79] 0.06 0.12 0.09
  | .won => arpeggio .triangle [60, 64, 67, 72, 76] 0.11 0.4 0.15
  | .lost => arpeggio .triangle [60, 56, 53, 48] 0.14 0.4 0.14

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
