import Game.Screen
import Game.Tuning
namespace Game
open Igata Draw

variable [Tuning]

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
  for s in streaks do
    let left := canvas.center s.first
    let right := canvas.center s.last
    box (Vec2.mix left right 0.5) ⟨right.x - left.x + canvas.cellSize + 1, canvas.cellSize + 1⟩ s.side.color 3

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

def drawStain (side : Side) (body : Vec2) (stain : Stain) : Draw Unit := do
  let marks : List (Float × Float × Float) := [(7, -5, 5), (-8, 3, 5.5), (2, 9, 5), (-5, -9, 4.5), (9, 5, 4.5), (0, 0, 7)]
  let shown := (stain.share * (marks.length.fastFloat + 0.5)).toUInt32.toNat
  for (x, y, size) in marks.take (if stain = .clean then 0 else shown + 1) do circle (body + ⟨x, y⟩) size side.other.color

def drawPainter (side : Side) (p : Painter) (kicked smeared : Bool) : Draw Unit :=
  match p with
  | .standing s => do
    let body := s.pos - s.facing * (if kicked then 2.5 else 0 : Float)
    circle (s.pos + ⟨0, 5⟩) 15 (ink.fade 0.3)
    segment body (body + s.facing * (22 : Float)) 11 ink
    segment (body + s.facing * (6 : Float)) (body + s.facing * (20 : Float)) 6 paper
    if smeared then circle body 19 side.other.deep
    circle body 15 ink
    circle body 12.5 paper
    circle body (3 + 8 * s.tank.share) side.color
    circle (body - ⟨3, 4⟩) 2.5 (paper.fade 0.8)
    drawStain side body s.stain
  | .submerged s => do
    circle s.pos 15 (side.deep.fade 0.45)
    circle (s.pos - ⟨0, 2⟩) 11 (side.shine.fade 0.55)
    circle (s.pos + s.facing * (6 : Float) - ⟨0, 2⟩) 3 paper
  | .burst _ => pure ()

def drawBurst (side : Side) (place : Vec2) (age : Fin n) : Draw Unit := do
  let t := age.val.fastFloat / n.fastFloat
  let far := 130 * (1 - (1 - t) * (1 - t))
  circle place far (paper.fade (0.9 * (1 - t))) 6
  for k in [0:12] do
    let angle := k.fastFloat * 0.5236 + 0.2
    let p := place + Vec2.polar (far * (if k % 2 = 0 then 1 else 0.7)) angle
    circle p (11 * (1 - t)) side.other.deep
    circle (p - ⟨0, 2⟩) (9 * (1 - t)) side.other.color

def drawRound (r : Round) (fx : Effects) : Draw Unit := do
  let among {n : Nat} (trail : Trail n Side) (side : Side) : Bool := Id.run do
    for (one, _) in trail do if one = side then return true
    return false
  let draw (diving : Bool) : Draw Unit := do
    for side in [Side.theirs, .mine] do
      let p := r.painters.get side
      if (p matches .submerged _) = diving then drawPainter side p (among fx.kick side) (among fx.smears side)
  through r.camera do
    drawInk r.canvas
    for ((side, place), age) in fx.ripples do posed (spread.during age .slowDown) place do circle place 15 side.shine 2.5
    for (ring, age) in fx.rings do posed (splash.during age .slowDown) ring.center do circle ring.center ring.radius paper 3
    draw true
    drawWalls atelier
    draw false
    for d in r.drops do drawDrop d
    for ((side, place), age) in fx.bursts do drawBurst side place age
  rect .zero ⟨screenW, boardTop⟩ ink

def drawTitleInk : Draw Unit := do
  for (x, y, size, side) in [(90.0, 90.0, 120.0, Side.mine), (215.0, 40.0, 50.0, .mine), (60.0, 235.0, 38.0, .mine), (870.0, 450.0, 120.0, .theirs), (745.0, 505.0, 50.0, .theirs), (905.0, 300.0, 38.0, .theirs)] do
    circle ⟨x, y + 6⟩ size side.deep
    circle ⟨x, y⟩ size side.color

def drawWorld (w : World) : Draw Unit := do
  if let some r := w.phase.round? then
    clear bareFloor
    drawRound r w.effects
  match w.phase with
  | .title t =>
    clear ink
    drawTitleInk
    t.screen.draw
  | .playing p => p.screen.draw
  | .closing c => c.screen.draw
  | .over o => (board o.round 0 : Ui.Pinned Empty Unit).draw; o.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.sweetie16 (drawWorld w)
end Game
