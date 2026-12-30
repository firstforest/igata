import Game.World
import Game.Tuning
import Game.Pictures
namespace Game
open Igata Draw

variable [Tuning]

def Tint.color : Tint → Color | .blue => Game.blue | .red => Game.red

structure Tiles where
  center : Vec2
  size : Float

def Tiles.place (t : Tiles) (s : Spot) : Vec2 :=
  t.center + ⟨(s.x.val.fastFloat - (cols.fastFloat - 1) / 2) * t.size, (s.y.val.fastFloat - (rows.fastFloat - 1) / 2) * t.size⟩

def drawFitted (picture : Picture Fitted) (p : Vec2) (tile : Float) : Draw Unit := picture.draw { pos := p, scale := tile / ({} : Fitted).tile } { tile }

def Tint.goal : Tint → Picture Fitted | .blue => blueGoal | .red => redGoal
def Tint.ball : Tint → Picture Fitted | .blue => blueBall | .red => redBall

def piecePicture : Piece → Picture Fitted | .ball tint => tint.ball | .rock => rock

def boardSize (tile : Float) : Vec2 := ⟨cols.fastFloat * tile, rows.fastFloat * tile⟩

def drawPit (p : Vec2) (tile : Float) : Draw Unit := do
  drawFitted slab p tile
  drawFitted pit p tile

def drawGround (p : Vec2) (tile : Float) : Cell → Draw Unit
  | .wall => drawFitted block p tile
  | .pit => drawPit p tile
  | .floor _ => drawFitted slab p tile
  | .goal tint _ => do
    drawFitted slab p tile
    drawFitted tint.goal p tile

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
  posed ((s.motion tiles).pose age) start do drawFitted (piecePicture s.piece) start tiles.size
  if s.fate = .home && s.steps.val ≤ age then
    let goal := tiles.place s.goal
    posed ((spark.over 20 .slowDown).pose (age - s.steps.val)) goal do freehand do circle goal (tiles.size * 0.4) shine (tiles.size * 0.08)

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
        unless moving.any (·.1.covers spot) do drawFitted (piecePicture piece) (tiles.place spot) tiles.size
    for (s, age) in moving do drawSlide tiles s age
end Game
