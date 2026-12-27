import Game.Paint
import Game.Actions
namespace Game
open Igata Ui

variable [Tuning]

def panel : Color := 0x232842

def plate (label : String) (focused : Bool) : Ui Empty Unit :=
  frame ⟨176, 84⟩ (fill := if focused then 0x4a4326 else panel) (edge := if focused then gold else 0x6f7aa8) (round := 12) do
    text label 21 (if focused then gold else paper)

def key (act : Act) (press : Action.Press) (label : String) (focused : Bool := false) : Ui Act Unit :=
  Ui.shortcut act press (focused := focused) do plate s!"{label} {Shortcuts.key press}" focused

abbrev perLine : Nat := 4

def LevelId.moved (id : LevelId) : Dir → LevelId
  | .left => ⟨id.val - 1, by omega⟩
  | .right => id.next?.getD id
  | .up => if id.val < perLine then id else ⟨id.val - perLine, by omega⟩
  | .down => if h : id.val + perLine < levelCount then ⟨id.val + perLine, h⟩ else id

def card (id : LevelId) (best : Option Pos) (focused : Bool) : Ui LevelId Unit :=
  button id (focused := focused) do
    frame ⟨190, 162⟩ (fill := if focused then 0x2f3760 else panel) (edge := if focused then gold else 0x3c4468) (round := 14) do
      column (gap := 8) do
        picture (boardSize 14) fun center => drawBoard { center, size := 14 } id.level.start.board
        text s!"{id.val + 1} {id.level.name}" 16 paper
        match best with
        | some moves => text s!"{moves.val}手で解けた" 13 (if moves.val ≤ id.level.shortest.val then gold else 0x9bdcff)
        | none => text "まだ" 13 (paper.fade 0.45)

def Phase.Choosing.screen (c : Phase.Choosing) (progress : Progress) : Ui (Answer LevelId LevelId) Unit :=
  let cards : Ui (Answer LevelId LevelId) Unit := column (gap := 16) do
    for line in List.range (levelCount / perLine) do
      row (gap := 16) do
        for id in (List.finRange levelCount).filter (·.val / perLine = line) do (card id (progress.bestOf id) (id == c.focus)).map .act
  column (gap := 20) do
    text "かたむき" 44 gold
    text "盤をかたむけて、玉を同じ色の輪へ" 18 paper
    onMove (fun dir => .look (c.focus.moved dir)) cards

inductive PlayAct | undo | restart | leave

def desk (id : LevelId) (moves : Nat) (board : Board) (fx : Effects) : Ui PlayAct Unit :=
  row (gap := 26) do
    frame ⟨176, 360⟩ (fill := panel) (edge := panel) (round := 14) do
      column (gap := 22) do
        text s!"{id.val + 1}" 44 gold
        text id.level.name 20 paper
        text s!"{moves}手" 34 paper
        text s!"最短 {id.level.shortest.val}手" 16 (paper.fade 0.6)
        text "矢印か、はらう" 14 (paper.fade 0.6)
    picture (boardSize 60) fun center => drawBoard { center, size := 60 } board fx
    column (gap := 20) do
      key .undo .undo "もどす"
      key .restart .restart "やりなおす"
      key .leave .leave "面をえらぶ"

def Phase.Playing.screen (p : Phase.Playing) (fx : Effects := {}) : Ui PlayAct Unit :=
  desk p.play.level p.play.moves p.play.now.board fx

def Ending.moves : Ending → Nat | .solved moves => moves.val | .fell before => before.moves + 1

def Phase.Settling.screen (s : Phase.Settling) (fx : Effects) : Ui Empty Unit :=
  posed .still do desk s.level s.ending.moves s.board fx

inductive ClearedAct | next (level : LevelId) | again | leave

def Phase.Cleared.screen (c : Phase.Cleared) : Ui ClearedAct Unit :=
  let shortest := c.level.level.shortest.val
  column (gap := 30) do
    text "とけた！" 56 gold
    text (if c.moves.val ≤ shortest then s!"{c.moves.val}手。いちばん短い" else s!"{c.moves.val}手。最短は{shortest}手") 22 paper
    row (gap := 20) do
      if let some level := c.level.next? then button (.next level) (focused := true) do plate "次の面" true
      key .again .restart "もう一度"
      key .leave .leave "面をえらぶ" (focused := c.level.next?.isNone)

inductive LostAct | takeBack | restart | leave

def Phase.Lost.screen (_l : Phase.Lost) : Ui LostAct Unit :=
  column (gap := 30) do
    text "玉が穴に落ちた" 44 redColor
    row (gap := 20) do
      key .takeBack .undo "もどす" (focused := true)
      key .restart .restart "やりなおす"
      key .leave .leave "面をえらぶ"
end Game
