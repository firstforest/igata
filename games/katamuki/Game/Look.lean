import Game.World
import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def drawBehind (board : Board) : Draw Unit := do
  drawBoard { center, size := 60 } board
  rect .zero ⟨960, 540⟩ (ink.fade 0.72)

def drawWorld (w : World) : Draw Unit := do
  clear ground
  screen
  match w.phase with
  | .choosing c => (c.screen w.progress).draw
  | .playing p => (p.screen w.effects).draw
  | .settling s => (s.screen w.effects).draw
  | .cleared c => drawBehind c.board; c.screen.draw
  | .lost l => drawBehind l.board; l.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := render (drawWorld w)
end Game
