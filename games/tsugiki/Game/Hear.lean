import Game.Phase
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .depart => arpeggio .square [60, 64, 67, 72] 0.07 0.18 0.12
  | .shoot => slide .triangle 900 420 0.06 0.06
  | .thunder _ => slide .noise 5000 300 0.22 0.14
  | .wave .. => slide .sine 140 50 0.3 0.2
  | .blast _ => slide .noise 1200 60 0.3 0.16
  | .hit _ => slide .square 260 120 0.05 0.03
  | .kill _ => slide .noise 2400 200 0.14 0.09 ++ slide .sine 220 60 0.12 0.10
  | .hurt => slide .saw 300 70 0.28 0.22
  | .gem => arpeggio .sine [84, 91] 0.04 0.07 0.05
  | .fruit => arpeggio .sine [72, 79, 84] 0.06 0.12 0.16
  | .bloom _ => arpeggio .triangle [67, 71, 74, 79, 83, 86] 0.05 0.3 0.2
  | .loot _ => arpeggio .square [76, 83, 88] 0.08 0.25 0.14
  | .plant => slide .sine 300 520 0.12 0.2
  | .uproot => slide .sine 420 200 0.14 0.2
  | .dead => slide .saw 220 40 0.9 0.22 ++ slide .noise 900 60 0.7 0.18

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
