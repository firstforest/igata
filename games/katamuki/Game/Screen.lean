import Game.Paint
namespace Game
open Igata Ui

variable [Tuning]

def panel : Color := 0x232842

def plate (act : Act) (keys : List Button) (label : String) (strong : Bool := false) : Ui Act Unit :=
  button act keys do
    frame ⟨176, 84⟩ (fill := if strong then 0x4a4326 else panel) (edge := if strong then gold else 0x6f7aa8) (round := 12) do
      text label 21 (if strong then gold else paper)

abbrev perLine : Nat := 4

def LevelId.moved (id : LevelId) : Dir → LevelId
  | .left => ⟨id.val - 1, by omega⟩
  | .right => id.next?.getD id
  | .up => if id.val < perLine then id else ⟨id.val - perLine, by omega⟩
  | .down => if h : id.val + perLine < levelCount then ⟨id.val + perLine, h⟩ else id

def Dir.key : Dir → Button | .left => .left | .right => .right | .up => .up | .down => .down

def card (id : LevelId) (best : Option Pos) (focused : Bool) : Ui LevelId Unit :=
  button id (if focused then [.confirm, .fire] else []) do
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
    (Listed.all : Array Dir).foldl (fun inner dir => onKey (.look (c.focus.moved dir)) [dir.key] inner) cards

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
      plate .undo [.one] "1 もどす"
      plate .restart [.two] "2 やりなおす"
      plate .leave [.three] "3 面をえらぶ"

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
      if let some level := c.level.next? then plate (.next level) [.confirm, .fire, .one] "1 次の面" (strong := true)
      plate .again [.two] "2 もう一度"
      plate .leave (if c.level.next?.isNone then [.three, .confirm, .fire] else [.three]) "3 面をえらぶ" (strong := c.level.next?.isNone)

inductive LostAct | takeBack | restart | leave

def Phase.Lost.screen (_l : Phase.Lost) : Ui LostAct Unit :=
  column (gap := 30) do
    text "玉が穴に落ちた" 44 redColor
    row (gap := 20) do
      plate .takeBack [.one, .confirm, .fire] "1 もどす" (strong := true)
      plate .restart [.two] "2 やりなおす"
      plate .leave [.three] "3 面をえらぶ"
end Game
