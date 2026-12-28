import Game.World
import Game.Actions
import Game.Palette
namespace Game
open Igata Ui

inductive PlayAct | again

def Tally.percent (t : Tally) (part : Nat) : Nat := part * 100 / t.whole

def gauge (width share : Float) (tint : Color) (center : Vec2) : Draw Unit := do
  Draw.box center ⟨width, 18⟩ (paper.fade 0.18) 9
  if share > 0 then Draw.rect (center - ⟨width / 2, 9⟩) ⟨max 18 (width * share), 18⟩ tint 9

def Round.screen (r : Round) : Pinned PlayAct Unit := do
  let tally := r.canvas.tally
  let tank := r.painter.tank.share
  pinned .topLeft (margin := 12) do
    row (gap := 14) do
      picture ⟨10, 36⟩ fun _ => pure ()
      text "ぬった広さ" 15 (paper.fade 0.75)
      text s!"{tally.percent tally.mine}%" 28 mineShine
  pinned .top (margin := 12) do
    row (gap := 14) do
      text "インク" 15 (paper.fade 0.75)
      picture ⟨220, 36⟩ (gauge 220 tank (if tank < 0.2 then accent else mineInk))
  pinned .topRight (margin := 12) do
    shortcut .again .again do
      frame ⟨150, 36⟩ (fill := wallSide) (edge := wallTop) (round := 10) do text s!"はじめから {Shortcuts.key Action.Press.again}" 15 paper
end Game
