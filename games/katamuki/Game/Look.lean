import Game.World
import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def drawBehind (board : Board) : Draw Unit := do
  drawBoard { center, size := 60 } board
  freehand do rect .zero ⟨960, 540⟩ (ground.fade 0.72)

def drawWorld (w : World) : Draw Unit := do
  clear ground
  match w.phase with
  | .choosing c => (c.screen w.kept).draw
  | .playing p => (p.screen w.effects).draw
  | .settling s => (s.screen w.effects).draw
  | .cleared c => drawBehind c.board; c.screen.draw
  | .lost l => drawBehind l.board; l.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn w.kept.theme (drawWorld w)
end Game
