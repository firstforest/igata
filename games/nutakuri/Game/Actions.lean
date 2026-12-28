import Igata
namespace Game
open Igata

/-- 遊びの操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := wasd, arrows
  /-- 狙う -/
  look : Hover := mouse
  /-- インクを撃つ -/
  spray : Aim := leftButton
  /-- 潜る -/
  dive : Hold := space, shiftLeft
  /-- はじめから塗る -/
  again : Press := keyR

def Aimed.place : Aimed → OnScreen | .began place | .going place => place
def Action.pointed (a : Action) : Option OnScreen := (a.spray.map Aimed.place) <|> a.look
end Game
