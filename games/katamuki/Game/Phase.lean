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

/-- 指 -/
machine Finger where
  /-- 離れている -/
  state Up
  /-- 触れている -/
  state Down where
    /-- 触れた所 -/
    start : Vec2
  /-- はらい終えた -/
  state Swept
  /-- 離す -/
  entry release : Up := {}
  /-- 触れる -/
  transition touch (_u : Up) (start : Vec2) : Down := { start }
  /-- はらう -/
  transition sweep (_d : Down) : Swept := {}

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
    /-- 指 -/
    finger : Finger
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
  transition begin (_c : Choosing) (level : LevelId) : Playing := { play := .start level, finger := .up .release }
  /-- 指を動かす -/
  transition feel (p : Playing) (finger : Finger) : Playing := { p with finger }
  /-- かたむける -/
  transition tilt (p : Playing) (turn : Turn) : Playing | Settling :=
    match turn with
    | .still => .playing p
    | .ongoing play => .playing { p with play }
    | .ended level board ending wait => .settling { level, board, ending, left := wait }
  /-- 一手もどす -/
  transition undo (p : Playing) : Playing := { play := p.play.undo.getD p.play, finger := .up .release }
  /-- やりなおす -/
  transition restart (p : Playing) : Playing := { play := .start p.play.level, finger := .up .release }
  /-- 面を選びに戻る -/
  transition leave (p : Playing) : Choosing := { focus := p.play.level }
  /-- 落ち着く -/
  transition settle (s : Settling) : Settling | Cleared | Lost :=
    match s.tick, s.ending with
    | some s, _ => .settling s
    | none, .solved moves => .cleared { level := s.level, board := s.board, moves }
    | none, .fell before => .lost { board := s.board, before }
  /-- 次の面か、もう一度 -/
  transition begin (_c : Cleared) (level : LevelId) : Playing := { play := .start level, finger := .up .release }
  /-- 面を選びに戻る -/
  transition leave (c : Cleared) : Choosing := { focus := c.level }
  /-- 落とす前にもどす -/
  transition takeBack (l : Lost) : Playing := { play := l.before, finger := .up .release }
  /-- やりなおす -/
  transition restart (l : Lost) : Playing := { play := .start l.before.level, finger := .up .release }
  /-- 面を選びに戻る -/
  transition leave (l : Lost) : Choosing := { focus := l.before.level }

/-- 起きたこと -/
inductive Cue
  | look
  | leave
  | start
  | undo
  | tilt (dir : Dir) (slides : Array Slide)
  | cleared
  | lost
end Game
