import Game.World
import Game.Actions
import Game.Palette
namespace Game
open Igata Ui

def Side.color : Side → Color | .mine => mineInk | .theirs => theirsInk
def Side.deep : Side → Color | .mine => mineDeep | .theirs => theirsDeep
def Side.shine : Side → Color | .mine => mineShine | .theirs => theirsShine

def Tally.share (t : Tally) (side : Side) : Float := (t.get side).fastFloat / t.whole.fastFloat
def Tally.percent (t : Tally) (side : Side) : String :=
  let tenths := t.get side * 1000 / t.whole
  s!"{tenths / 10}.{tenths % 10}%"

def gauge (width share : Float) (tint : Color) (center : Vec2) : Draw Unit := do
  Draw.box center ⟨width, 18⟩ (paper.fade 0.18) 9
  if share > 0 then Draw.rect (center - ⟨width / 2, 9⟩) ⟨max 18 (width * share), 18⟩ tint 9

def tug (size : Vec2) (tally : Tally) (center : Vec2) : Draw Unit := do
  Draw.box center size bareFloor
  let corner := center - size * (0.5 : Float)
  let theirs := size.x * tally.share .theirs
  Draw.rect corner ⟨size.x * tally.share .mine, size.y⟩ mineInk
  Draw.rect (corner + ⟨size.x - theirs, 0⟩) ⟨theirs, size.y⟩ theirsInk

inductive StartAct | start

def Phase.Title.screen (_t : Phase.Title) : Ui StartAct Unit :=
  anywhere .start do
    column (gap := 24) do
      text "ぬたくり" 72 mineShine
      text "時間が切れた時、広く塗っていた方が勝ち" 20 paper
      picture ⟨10, 8⟩ fun _ => pure ()
      text "歩く: WASD、矢印　　撃つ: 左ボタン　　潜る: Space、Shift" 18 (paper.fade 0.8)
      text "自分の色に潜ると、速く動けて、インクが戻り、浴びたインクも落ちる" 18 (paper.fade 0.8)
      text "インクを浴びせ続けると、相手がはじけて、まわりが自分の色になる" 18 (paper.fade 0.8)
      picture ⟨10, 8⟩ fun _ => pure ()
      text "Enterか、クリックではじめる" 20 accent

inductive PlayAct | again

def board (r : Round) (steps : Nat) : Pinned Act Unit := do
  let tally := r.canvas.tally
  let tank := match r.painters.mine.body? with | some b => b.tank.share | none => 0
  let seconds := (steps + 59) / 60
  pinned .topLeft (margin := 12) do
    row (gap := 12) do
      text "インク" 15 (paper.fade 0.75)
      picture ⟨150, 36⟩ (gauge 150 tank (if tank < 0.2 then accent else mineInk))
  pinned .top (margin := 6) do
    row (gap := 14) do
      text (tally.percent .mine) 20 mineInk
      column (gap := 4) do
        text s!"{seconds}" 28 (if steps ≤ 600 then accent else paper)
        picture ⟨250, 14⟩ (tug ⟨250, 14⟩ tally)
      text (tally.percent .theirs) 20 theirsInk

def Phase.Playing.screen (p : Phase.Playing) : Pinned PlayAct Unit := do
  board p.round p.left.val
  if let .burst b := p.round.painters.mine then
    pinned .bottom (margin := 66) do
      picture ⟨300, 48⟩ fun center => do
        Draw.box center ⟨300, 48⟩ theirsInk 16
        Draw.box center ⟨296, 44⟩ ink 14
        Draw.text s!"はじけた！ あと{(b.left.val + 59) / 60}秒で戻る" center 18 paper
  pinned .topRight (margin := 12) do
    shortcut .again .again do
      frame ⟨150, 36⟩ (fill := wallSide) (edge := wallTop) (round := 10) do text s!"はじめから {Shortcuts.key Action.Press.again}" 15 paper

def Phase.Closing.screen (c : Phase.Closing) : Pinned Empty Unit := do
  board c.round 0
  pinned .center (margin := 0) do
    frame ⟨420, 120⟩ (fill := ink) (edge := accent) (round := 24) do text "そこまで！" 56 accent

def Verdict.words : Verdict → String × Color
  | .won => ("勝ち！", mineShine)
  | .lost => ("負け…", theirsInk)
  | .drawn => ("引き分け", paper)

def Phase.Over.screen (o : Phase.Over) : Ui StartAct Unit :=
  let tally := o.round.canvas.tally
  let (words, tint) := tally.verdict.words
  anywhere .start do
    frame ⟨620, 320⟩ (fill := ink) (edge := tint) (round := 28) do
      column (gap := 26) do
        text words 60 tint
        row (gap := 60) do
          text (tally.percent .mine) 38 mineInk
          text (tally.percent .theirs) 38 theirsInk
        picture ⟨520, 26⟩ (tug ⟨520, 26⟩ tally)
        text "Enterか、クリックでもう一度" 18 (paper.fade 0.8)
end Game
