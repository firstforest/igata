import Game.Round
namespace Game
open Igata

/-- しようとすること -/
structure Order where
  walk : Vec2
  look : Option Vec2
  spray : Option Vec2
  dive : Bool

/-- 決めた後 -/
structure Decided where
  orders : Both fun _ => Order
  trigger : Trigger
  rival : Rival

/-- 動いた後 -/
structure Walked where
  painters : Both fun _ => Painter
  crossing : Array Cue

/-- 撃った後 -/
structure Sprayed where
  painters : Both fun _ => Painter
  shots : Array Drop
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
