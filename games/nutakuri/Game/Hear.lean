import Game.Round
namespace Game
open Igata Sound

def hear : Cue → Sound
  | .start => arpeggio .triangle [60, 67, 72] 0.06 0.14 0.1
  | .shoot .theirs => []
  | .shoot .mine => slide .sine 520 210 0.06 0.07 ++ slide .noise 2400 900 0.04 0.02
  | .dry => slide .square 150 110 0.07 0.04
  | .sink => slide .sine 420 120 0.16 0.14
  | .surface => slide .sine 150 460 0.12 0.12
  | .filled => arpeggio .triangle [76, 83] 0.06 0.14 0.09
  | .splat _ => slide .sine 240 90 0.08 0.08 ++ slide .noise 1100 300 0.07 0.05
  | .ripple .theirs _ => []
  | .ripple .mine _ => slide .sine 190 260 0.05 0.03
  | .smeared .mine => slide .square 300 170 0.07 0.06
  | .smeared .theirs => slide .triangle 760 980 0.05 0.09
  | .burst .mine _ => slide .sine 300 45 0.5 0.3 ++ slide .noise 1800 200 0.45 0.16
  | .burst .theirs _ => slide .sine 220 60 0.3 0.24 ++ slide .noise 2600 400 0.3 0.12 ++ arpeggio .triangle [72, 76, 79, 84] 0.05 0.16 0.12
  | .returned .mine => arpeggio .sine [60, 67, 72] 0.06 0.14 0.12
  | .returned .theirs => []
  | .hurry => tone .triangle 880 0.08 0.09
  | .closed => slide .square 980 880 0.45 0.07
  | .result .won => arpeggio .triangle [60, 64, 67, 72, 76] 0.1 0.4 0.15
  | .result .lost => arpeggio .triangle [60, 56, 53, 48] 0.13 0.4 0.13
  | .result .drawn => arpeggio .triangle [60, 65, 60] 0.13 0.3 0.13

@[export game_hear] def heard (cues : Array Cue) : FloatArray := encode (cues.toList.map hear)
end Game
