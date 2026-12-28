import Game.Round
namespace Game
open Igata

/-- 動いた後 -/
structure Walked where
  painter : Painter
  crossing : Array Cue

/-- 撃った後 -/
structure Sprayed where
  painter : Painter
  shot : Option Drop
  dry : Bool

/-- 飛んだ後 -/
structure Flown where
  drops : Array Drop
  landed : Array Splat
  dripped : Array Splat

/-- 次の様子 -/
structure Next where
  round : Round
end Game
