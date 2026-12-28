import Game.Phase
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .repaint => arpeggio .sine [76, 83] 0.04 0.1 0.08
  | .start => arpeggio .square [60, 64, 67, 72, 76] 0.07 0.16 0.1
  | .grab => slide .triangle 300 620 0.09 0.16
  | .tooHeavy _ => slide .square 130 95 0.13 0.09
  | .throw weight _ => slide .sine (760 / weight.fastFloat.sqrt) 180 0.2 0.18 ++ slide .noise 2600 500 0.14 0.08
  | .slip => arpeggio .triangle [79, 74, 84] 0.05 0.09 0.12
  | .kick => slide .triangle 240 520 0.07 0.1
  | .flame => slide .noise 900 300 0.14 0.07
  | .uproot _ => slide .noise 200 900 0.35 0.2 ++ slide .sine 45 120 0.3 0.24
  | .thud _ => slide .sine 130 50 0.12 0.16
  | .stomp _ => slide .sine 95 35 0.35 0.28 ++ slide .noise 500 80 0.25 0.14
  | .blast _ => slide .noise 1600 60 0.4 0.24 ++ slide .sine 160 40 0.35 0.2
  | .hit _ => slide .square 330 110 0.09 0.09
  | .wreck wrecks =>
    let felled := slide .noise 3000 300 0.13 0.1 ++ slide .triangle 500 900 0.1 0.09
    if wrecks.any (·.kind matches .thing _) then felled ++ slide .noise 4200 200 0.34 0.2 ++ arpeggio .square [52, 47, 40] 0.05 0.12 0.12 else felled
  | .hurt => slide .saw 320 90 0.22 0.16
  | .levelUp _ => arpeggio .triangle [60, 64, 67, 72, 76, 79, 84] 0.06 0.28 0.16
  | .won => arpeggio .square [67, 67, 67, 72, 76, 79, 84] 0.12 0.4 0.12
  | .lost => arpeggio .triangle [64, 60, 57, 52] 0.16 0.4 0.15

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
