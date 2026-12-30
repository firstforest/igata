import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def drawWorld (w : World) : Draw Unit := do
  clear ground
  match w.phase with
  | .title t =>
    drawKeepEmblem
    t.screen.draw
  | .playing p =>
    drawField p.battle w.effects
    p.battle.screen.draw
  | .over o =>
    drawField o.battle w.effects
    freehand do rect .zero ⟨screenW, screenH⟩ (ink.fade 0.7)
    o.screen.draw
where
  drawKeepEmblem : Draw Unit := do
    for (x, side) in [(130.0, Side.mine), (830.0, .theirs)] do
      for (k, kind) in [(0.0, Kind.soldier .sword), (1.0, .soldier .bow), (2.0, .soldier .sword)] do drawLooking (side.troop kind) ⟨x, 230 + 40 * k⟩ none

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.plain (drawWorld w)
end Game
