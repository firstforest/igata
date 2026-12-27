import Game.Phase
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .start => arpeggio .square [60, 64, 67, 72] 0.07 0.18 0.12
  | .shoot => slide .triangle 900 420 0.07 0.10
  | .spit => slide .sine 180 90 0.16 0.12
  | .thunder _ => slide .noise 5000 300 0.22 0.16
  | .wave .. => slide .sine 140 50 0.3 0.2
  | .burst _ => slide .noise 1200 60 0.35 0.24
  | .hit _ => slide .square 260 120 0.05 0.05
  | .kill _ => slide .noise 2400 200 0.16 0.14 ++ slide .sine 220 60 0.14 0.16
  | .hurt => slide .saw 300 70 0.28 0.22
  | .pickup => arpeggio .sine [84, 91] 0.04 0.07 0.08
  | .levelUp => arpeggio .triangle [67, 71, 74, 79, 83] 0.06 0.25 0.16
  | .choose => arpeggio .square [72, 79] 0.06 0.12 0.10
  | .mend _ => []
  | .dead => slide .saw 220 40 0.9 0.22 ++ slide .noise 900 60 0.7 0.18

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
