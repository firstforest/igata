import Game.World
import Game.Tuning
namespace Game
open Igata Draw

variable [Tuning]

def ink : Color := 0x0f1220
def paper : Color := 0xf4f1e8
def gold : Color := 0xffd166
def stone : Color := 0xa9a294

def Tint.color : Tint → Color | .blue => blueColor | .red => redColor
def Dir.vec : Dir → Vec2 | .left => ⟨-1, 0⟩ | .right => ⟨1, 0⟩ | .up => ⟨0, -1⟩ | .down => ⟨0, 1⟩

structure Tiles where
  center : Vec2
  size : Float

def Tiles.place (t : Tiles) (s : Spot) : Vec2 :=
  t.center + ⟨(s.x.val.fastFloat - (cols.fastFloat - 1) / 2) * t.size, (s.y.val.fastFloat - (rows.fastFloat - 1) / 2) * t.size⟩

def boardSize (tile : Float) : Vec2 := ⟨cols.fastFloat * tile, rows.fastFloat * tile⟩

def drawFloor (p : Vec2) (tile : Float) : Draw Unit := box p ⟨tile * 0.94, tile * 0.94⟩ floorColor (tile * 0.12)

def drawWall (p : Vec2) (tile : Float) : Draw Unit := do
  box p ⟨tile * 1.02, tile * 1.02⟩ (wallColor.mix ink 0.45) (tile * 0.1)
  box (p + ⟨0, tile * -0.06⟩) ⟨tile * 0.96, tile * 0.88⟩ wallColor (tile * 0.12)

def drawPit (p : Vec2) (tile : Float) : Draw Unit := do
  drawFloor p tile
  circle p (tile * 0.4) (ink.fade 0.55)
  circle (p + ⟨0, tile * 0.04⟩) (tile * 0.34) ink

def drawGround (p : Vec2) (tile : Float) : Cell → Draw Unit
  | .wall => drawWall p tile
  | .pit => drawPit p tile
  | .floor _ => drawFloor p tile
  | .goal tint _ => do
    drawFloor p tile
    circle p (tile * 0.36) (tint.color.fade 0.18)
    circle p (tile * 0.36) tint.color (tile * 0.08)

def drawPiece (p : Vec2) (tile : Float) : Piece → Draw Unit
  | .ball tint => do
    circle (p + ⟨0, tile * 0.07⟩) (tile * 0.29) (ink.fade 0.45)
    circle p (tile * 0.28) tint.color
    circle (p + ⟨tile * -0.09, tile * -0.1⟩) (tile * 0.07) (paper.fade 0.85)
  | .rock => do
    box (p + ⟨0, tile * 0.07⟩) ⟨tile * 0.66, tile * 0.62⟩ (ink.fade 0.45) (tile * 0.18)
    box p ⟨tile * 0.64, tile * 0.6⟩ stone (tile * 0.18)
    segment (p + ⟨tile * -0.14, tile * -0.1⟩) (p + ⟨tile * 0.08, tile * -0.14⟩) (tile * 0.06) (paper.fade 0.4)

def vanish : Change := .grow 1 0.2 ++ .fade 1 0
def spark : Change := .grow 0.6 1.7 ++ .fade 1 0

def Slide.motion (s : Slide) (tiles : Tiles) : Motion :=
  let rolling := Change.slide .zero (tiles.place s.goal - tiles.place s.start) |>.over s.steps.val
  match s.fate with
  | .rests => rolling
  | .home | .sinks => rolling ++ (vanish.over 12 .speedUp |>.after s.steps.val)

def Slide.covers (s : Slide) (spot : Spot) : Bool := s.fate = .rests && s.goal = spot

def Slide.fillsLater (s : Slide) (age : Nat) : Bool := s.fate = .sinks && s.piece = .rock && age < s.steps.val + 6

def drawSlide (tiles : Tiles) (s : Slide) (age : Nat) : Draw Unit := do
  let start := tiles.place s.start
  posed ((s.motion tiles).pose age) start do drawPiece start tiles.size s.piece
  if s.fate = .home && s.steps.val ≤ age then
    let goal := tiles.place s.goal
    posed ((spark.over 20 .slowDown).pose (age - s.steps.val)) goal do circle goal (tiles.size * 0.4) paper (tiles.size * 0.08)

def leaning (dir : Dir) : Motion :=
  let out := dir.vec * sway.val
  (Change.slide .zero out |>.over 5 .slowDown) ++ (Change.slide .zero (.zero - out) |>.over 9 .slowDown |>.after 5)

def drawBoard (tiles : Tiles) (board : Board) (fx : Effects := {}) : Draw Unit := do
  let mut lean := Pose.still
  for (dir, age) in fx.sway do lean := (leaning dir).pose age.val
  let mut moving : Array (Slide × Nat) := #[]
  for (s, age) in fx.slides do moving := moving.push (s, age.val)
  posed lean tiles.center do
    for spot in Spot.all do drawGround (tiles.place spot) tiles.size (board.get spot)
    for (s, age) in moving do if s.fillsLater age then drawPit (tiles.place s.goal) tiles.size
    for spot in Spot.all do
      if let some piece := (board.get spot).piece? then
        unless moving.any (·.1.covers spot) do drawPiece (tiles.place spot) tiles.size piece
    for (s, age) in moving do drawSlide tiles s age
end Game
