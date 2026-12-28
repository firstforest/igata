import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def Side.color : Side → Color | .mine => mineInk | .theirs => theirsInk
def Side.deep : Side → Color | .mine => mineDeep | .theirs => theirsDeep

def drawInk (canvas : @& Canvas) : Draw Unit := do
  let streaks := canvas.streaks
  let spill : Float := 5
  let high := canvas.cellSize + spill
  let band (s : Streak) (drop : Float) (tint : Color) : Draw Unit := do
    let left := canvas.center s.first
    let right := canvas.center s.last
    box (Vec2.mix left right 0.5 + ⟨0, drop⟩) ⟨right.x - left.x + high, high⟩ tint (high / 2)
    for tip in [left, right] do circle (tip + ⟨0, drop⟩) 9 tint
  for s in streaks do band s 3 s.side.deep
  for s in streaks do band s 0 s.side.color

def drawWalls (plan : Plan) : Draw Unit := do
  let walls := (Spot.all : List Block).filter (plan.blocks[·] = .wall)
  let middle (b : Block) : Vec2 := ⟨(b.x.val.fastFloat + 0.5) * blockSize, (b.y.val.fastFloat + 0.5) * blockSize⟩
  for b in walls do box (middle b + ⟨0, 5⟩) ⟨blockSize + 1, blockSize + 1⟩ wallSide
  for b in walls do box (middle b - ⟨0, 4⟩) ⟨blockSize + 1, blockSize + 1⟩ wallTop

def splash : Change := .grow 0.5 1.25 ++ .fade 0.8 0
def spread : Change := .grow 0.4 1.6 ++ .fade 0.8 0

def drawDrop (d : Drop) : Draw Unit := do
  let share := d.left.val.fastFloat / d.flight.val.fastFloat
  let height := 4 * share * (1 - share) * 5 * d.flight.val.fastFloat.sqrt
  circle d.pos 5 (ink.fade 0.22)
  circle (d.pos - ⟨0, height⟩) 8.5 d.side.deep
  circle (d.pos - ⟨0, height + 1⟩) 7 d.side.color

def drawPainter (p : Painter) (kicked : Bool) : Draw Unit :=
  match p with
  | .standing s => do
    let body := s.pos - s.facing * (if kicked then 2.5 else 0 : Float)
    circle (s.pos + ⟨0, 5⟩) 15 (ink.fade 0.3)
    segment body (body + s.facing * (22 : Float)) 11 ink
    segment (body + s.facing * (6 : Float)) (body + s.facing * (20 : Float)) 6 paper
    circle body 15 ink
    circle body 12.5 paper
    circle body (3 + 8 * s.tank.share) mineInk
    circle (body - ⟨3, 4⟩) 2.5 (paper.fade 0.8)
  | .submerged s => do
    circle s.pos 15 (mineDeep.fade 0.45)
    circle (s.pos - ⟨0, 2⟩) 11 (mineShine.fade 0.55)
    circle (s.pos + s.facing * (6 : Float) - ⟨0, 2⟩) 3 paper

def drawWorld (w : World) : Draw Unit := do
  let r := w.round
  clear bareFloor
  through r.camera do
    drawInk r.canvas
    for (place, age) in w.effects.ripples do posed (spread.during age .slowDown) place do circle place 15 mineShine 2.5
    for (s, age) in w.effects.splashes do posed (splash.during age .slowDown) s.center do circle s.center s.radius paper 3
    if r.painter matches .submerged _ then drawPainter r.painter false
    drawWalls atelier
    if r.painter matches .standing _ then drawPainter r.painter (w.effects.kick.size > 0)
    for d in r.drops do drawDrop d
  rect .zero ⟨screenW, boardTop⟩ ink
  r.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.sweetie16 (drawWorld w)
end Game
