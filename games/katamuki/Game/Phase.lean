import Game.Level
namespace Game
open Igata

/-- 転がった先 -/
inductive Fate
  /-- 止まる -/
  | rests
  /-- 輪に入る -/
  | home
  /-- 穴に落ちる -/
  | sinks
deriving DecidableEq

/-- 転がった駒 -/
structure Slide where
  /-- 駒 -/
  piece : Piece
  /-- 出た升 -/
  start : Spot
  /-- 着いた升 -/
  goal : Spot
  /-- 転がった先 -/
  fate : Fate
  /-- 着くまで -/
  steps : Pos

/-- 解いている途中 -/
structure Play where
  /-- 面 -/
  level : LevelId
  /-- 今の盤 -/
  now : Puzzle
  /-- 前の盤(新しい順) -/
  past : List Puzzle

namespace Play
def start (level : LevelId) : Play := { level, now := level.level.start, past := [] }
def moves (p : Play) : Nat := p.past.length
def undo (p : Play) : Option Play := match p.past with | [] => none | now :: past => some { p with now, past }
def follow (p : Play) (now : Puzzle) : Play := { p with now, past := p.now :: p.past }
end Play

/-- 終わり方 -/
inductive Ending
  /-- 解けた -/
  | solved (moves : Pos)
  /-- 玉を落とした -/
  | fell (before : Play)

/-- 一手の結果 -/
inductive Turn
  | still
  | ongoing (next : Play)
  | ended (level : LevelId) (board : Board) (ending : Ending) (wait : Pos)

/-- 場面 -/
machine Phase where
  /-- 面を選ぶ -/
  state Choosing where
    /-- 選択中 -/
    focus : LevelId
  /-- 解いている -/
  state Playing where
    /-- 解いている途中 -/
    play : Play
  /-- 転がり終わるのを待つ -/
  state Settling has Timed where
    /-- 面 -/
    level : LevelId
    /-- 終わりの盤 -/
    board : Board
    /-- 終わり方 -/
    ending : Ending
  /-- 解けた -/
  state Cleared where
    /-- 面 -/
    level : LevelId
    /-- 終わりの盤 -/
    board : Board
    /-- 手数 -/
    moves : Pos
  /-- 玉を落とした -/
  state Lost where
    /-- 終わりの盤 -/
    board : Board
    /-- 落とす前 -/
    before : Play
  /-- 起動 -/
  entry boot : Choosing := { focus := 0 }
  /-- 選択中を動かす -/
  transition regard (_c : Choosing) (focus : LevelId) : Choosing := { focus }
  /-- 面を始める -/
  transition begin (_c : Choosing) (level : LevelId) : Playing := { play := .start level }
  transition tilt (p : Playing) (turn : Turn) : /-- かたむける -/ Playing | /-- 決着がつく -/ Settling :=
    match turn with
    | .still => .playing p
    | .ongoing play => .playing { play }
    | .ended level board ending wait => .settling { level, board, ending, left := wait }
  /-- 一手もどす -/
  transition undo (p : Playing) : Playing := { play := p.play.undo.getD p.play }
  /-- やりなおす -/
  transition restart (p : Playing) : Playing := { play := .start p.play.level }
  /-- 面を選びに戻る -/
  transition leave (p : Playing) : Choosing := { focus := p.play.level }
  transition settle (s : Settling) : /-- 転がる -/ Settling | /-- 解ける -/ Cleared | /-- 玉が落ちる -/ Lost :=
    match s.tick, s.ending with
    | some s, _ => .settling s
    | none, .solved moves => .cleared { level := s.level, board := s.board, moves }
    | none, .fell before => .lost { board := s.board, before }
  /-- 次の面か、もう一度 -/
  transition begin (_c : Cleared) (level : LevelId) : Playing := { play := .start level }
  /-- 面を選びに戻る -/
  transition leave (c : Cleared) : Choosing drops board, moves := { focus := c.level }
  /-- 落とす前にもどす -/
  transition takeBack (l : Lost) : Playing drops board := { play := l.before }
  /-- やりなおす -/
  transition restart (l : Lost) : Playing drops board := { play := .start l.before.level }
  /-- 面を選びに戻る -/
  transition leave (l : Lost) : Choosing drops board := { focus := l.before.level }

/-- 起きたこと -/
inductive Cue
  | look
  | leave
  | start
  | undo
  | tilt (dir : Dir) (slides : Array Slide)
  | cleared
  | lost
  | repaint
end Game
