import Game.Phase
import Game.Tuning
namespace Game
open Igata

variable [Tuning]

inductive Stop
  | rests (goal : Spot) (cell : Cell)
  | home (goal : Spot)
  | sinks (goal : Spot)

def Board.travel (b : Board) (p : Piece) (here : Stop) : List Spot → Stop
  | [] => here
  | next :: beyond => match b.get next with
    | .wall | .floor (some _) | .goal _ (some _) => here
    | .pit => .sinks next
    | .floor none => b.travel p (.rests next (.floor (some p))) beyond
    | .goal tint none =>
      if h : p = .ball tint then .home next else b.travel p (.rests next (.goal tint (some ⟨p, h⟩))) beyond

structure Rolled where
  board : Board
  slides : Array Slide

def Rolled.arrive (r : Rolled) (board : Board) (piece : Piece) (start goal : Spot) (fate : Fate) : Rolled :=
  match Pos.of? (start.distance goal * pace.nat) with
  | some steps => { board, slides := r.slides.push { piece, start, goal, fate, steps } }
  | none => r

def Rolled.release (dir : Dir) (r : Rolled) (start : Spot) : Rolled :=
  let cell := r.board.get start
  match cell.lift with
  | none => r
  | some (piece, bare) =>
    let lifted := r.board.set start bare
    match lifted.travel piece (.rests start cell) (start.ahead dir) with
    | .rests goal cell => r.arrive (lifted.set goal cell) piece start goal .rests
    | .home goal => r.arrive lifted piece start goal .home
    | .sinks goal => r.arrive (match piece with | .rock => lifted.set goal (.floor none) | .ball _ => lifted) piece start goal .sinks

/-- 転がる -/
stage roll (dir : Dir) (play : @& Play) : Rolled :=
  (Spot.frontFirst dir).foldl (Rolled.release dir) { board := play.now.board, slides := #[] }

/-- 決まる -/
stage judge (play : @& Play) (rolled : @& Rolled) : Turn :=
  let ended (ending : Ending) : Turn :=
    .ended play.level rolled.board ending (.add 1 (rolled.slides.foldl (max · ·.steps.val) 0 + settleSteps.nat))
  if rolled.slides.isEmpty then .still
  else if rolled.slides.any fun s => s.piece.isBall && s.fate = .sinks then ended (.fell play)
  else match Puzzle.of? rolled.board with
    | some now => .ongoing (play.follow now)
    | none => ended (.solved (.add 1 play.moves))

/-- 知らせる -/
stage signal (dir : Dir) (rolled : @& Rolled) : Array Cue := #[.tilt dir rolled.slides]

/-- 一手 -/
flow takeTurn : Dir → Play → Turn × Array Cue :=
  roll → judge → signal
end Game
