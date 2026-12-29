import Game.World
import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def farther (eye : Camera) (depth : Float) : Camera :=
  { eye with focus := ⟨eye.focus.x * depth, eye.reach.y + (eye.focus.y - eye.reach.y) * depth⟩ }

def drawHills (eye : Camera) (depth gap height : Float) (c : Color) : Draw Unit := do
  let view := farther eye depth
  through view do
    let first := (view.focus.x / gap).floor - 3
    for i in [0:8] do
      let k := first + i.fastFloat
      let size := height * (1 + 0.28 * (k * 2.4).sin)
      circle ⟨k * gap, 640 - size * 0.35⟩ size c

def drawClouds (eye : Camera) (clock : Nat) : Draw Unit := do
  let view := farther eye 0.08
  through view do
    let drift := clock.fastFloat * 0.15
    let first := ((view.focus.x + drift) / 330).floor - 2
    for i in [0:5] do
      let k := first + i.fastFloat
      let p : Vec2 := ⟨k * 330 - drift, 90 + 40 * (k * 1.7).sin⟩
      for (d, r) in [((⟨-34, 6⟩ : Vec2), (22 : Float)), (⟨0, -6⟩, 32), (⟨36, 6⟩, 24)] do circle (p + d) r (paper.fade 0.75)

def drawSky (eye : Camera) (clock : Nat) : Draw Unit := do
  drawClouds eye clock
  drawHills eye 0.2 260 230 farHill
  drawHills eye 0.4 210 160 nearHill

def drawTile (field : Field) (x y : Int) : Draw Unit := do
  let p : Vec2 := ⟨edge x + tile / 2, edge y + tile / 2⟩
  let bare := !(field.tileAt x (y - 1) matches .soil)
  match field.tileAt x y with
  | .air => pure ()
  | .soil =>
    box p ⟨tile + 1, tile + 1⟩ soil
    if bare then
      box (p + ⟨0, -14⟩) ⟨tile + 1, 14⟩ grass
      for i in [0:3] do circle (p + ⟨-13 + 13 * i.fastFloat, -7⟩) 6.5 grass
    else circle (p + ⟨if (x + y) % 2 = 0 then -8 else 9, if x % 3 = 0 then 8 else -6⟩) 3 bark
  | .branch =>
    box (p + ⟨0, -13⟩) ⟨tile + 2, 13⟩ bark 5
    circle (p + ⟨-8, -20⟩) 5 grass
    circle (p + ⟨10, -5⟩) 5 grass
  | .thorn =>
    for i in [0:3] do polygon 3 (p + ⟨-13 + 13 * i.fastFloat, 11⟩) 12 (if bare then thorn else deepThorn) (-1.5708)
  | .mushroom =>
    box (p + ⟨0, 8⟩) ⟨18, 26⟩ paper 6
    box (p + ⟨0, -9⟩) ⟨44, 22⟩ mushroom 11
    for d in [(-12 : Float), 1, 13] do circle (p + ⟨d, -11⟩) 3.5 paper

def drawField (field : Field) (eye : Camera) : Draw Unit := do
  let seen := eye.shown
  for x in cells seen.corner.x seen.farCorner.x do
    for y in cells seen.corner.y seen.farCorner.y do drawTile field x y

def drawLift (l : Lift) (clock : Nat) : Draw Unit := do
  let p := l.pos clock
  box (p + ⟨0, 7⟩) ⟨tile * 2, 14⟩ leaf 7
  segment (p + ⟨-32, 5⟩) (p + ⟨32, 5⟩) 2 (paper.fade 0.6)
  for d in [(-18 : Float), 0, 18] do segment (p + ⟨d, 5⟩) (p + ⟨d + 7, 11⟩) 2 (paper.fade 0.4)

def drawDrop (p : Vec2) (sway : Float) : Draw Unit := do
  let p := p + ⟨0, 3 * sway.sin⟩
  polygon 3 (p + ⟨0, -6⟩) 8 water (-1.5708)
  circle (p + ⟨0, 2⟩) 7.5 water
  circle (p + ⟨-2.5, 1⟩) 2.2 (paper.fade 0.9)

def drawBud (spot : Spot) (open_ : Float) : Draw Unit := do
  let p := spot.center
  segment (p + ⟨0, 20⟩) (p + ⟨0, -14⟩) 4 leaf
  circle (p + ⟨7, 6⟩) 5 leaf
  if open_ > 0 then
    for i in [0:6] do circle (p + ⟨0, -20⟩ + Vec2.polar (10 * open_) (i.fastFloat * 1.0472)) (4 + 4 * open_) petal
    circle (p + ⟨0, -20⟩) 6 pollen
  else box (p + ⟨0, -20⟩) ⟨12, 18⟩ bud 6

def drawPond (spot : Spot) (clock : Nat) : Draw Unit := do
  let p := spot.center + ⟨0, 18⟩
  box p ⟨100, 18⟩ water 9
  box (p + ⟨6 * (clock.fastFloat * 0.05).sin, -3⟩) ⟨56, 4⟩ (paper.fade 0.5) 2
  segment (p + ⟨38, 0⟩) (p + ⟨38, -52⟩) 4 leaf
  box (p + ⟨38, -56⟩) ⟨10, 26⟩ bark 5
  segment (p + ⟨30, 0⟩) (p + ⟨24, -40⟩) 3 leaf
  box (p + ⟨-30, -8⟩) ⟨26, 8⟩ grass 4

def drawBugBody (p : Vec2) (species : Species) (side : LeftRight) (crouch : Float) : Draw Unit := do
  let s := side.sign
  match species with
  | .ladybug =>
    circle (p + ⟨s * 11, 3⟩) 7 ink
    box p ⟨28, 22⟩ ladybug 11
    box (p + ⟨0, 9⟩) ⟨26, 6⟩ ink 3
    segment (p + ⟨0, -10⟩) (p + ⟨0, 6⟩) 2 ink
    circle (p + ⟨-7, -2⟩) 3 ink
    circle (p + ⟨7, -2⟩) 3 ink
  | .hopper =>
    let knee := -16 + 8 * crouch
    segment (p + ⟨-s * 4, 2⟩) (p + ⟨-s * 13, knee⟩) 4 hopperLeg
    segment (p + ⟨-s * 13, knee⟩) (p + ⟨-s * 15, 11⟩) 4 hopperLeg
    box (p + ⟨0, 2⟩) ⟨30, 13⟩ hopper 6
    circle (p + ⟨s * 13, -1⟩) 7 hopper
    circle (p + ⟨s * 15, -3⟩) 2.5 ink

def drawBug (b : Bug) : Draw Unit :=
  match b with
  | .ladybug l => drawBugBody l.pos .ladybug l.facing 0
  | .hopper (.crouching c) => drawBugBody c.pos .hopper c.facing 1
  | .hopper (.leaping l) => drawBugBody l.pos .hopper l.facing 0

structure Stance where
  size : Vec2
  legs : Float
  smiling : Bool := true

def drawFrogBody (p : Vec2) (side : LeftRight) (stance : Stance) : Draw Unit := do
  let s := side.sign
  let size := stance.size
  let foot := p.y + Frog.half.y
  let body : Vec2 := ⟨p.x, foot - size.y / 2 - stance.legs⟩
  for d in [(-9 : Float), 9] do
    segment ⟨p.x + d, body.y + size.y * 0.3⟩ ⟨p.x + d * 1.2, foot - 2⟩ 6 frogShade
    box ⟨p.x + d * 1.2 + s * 3, foot - 2⟩ ⟨13, 5⟩ frogShade 2.5
  box body size frogSkin (min size.x size.y / 2)
  box (body + ⟨s * 3, size.y * 0.18⟩) ⟨size.x * 0.6, size.y * 0.5⟩ belly (size.y * 0.22)
  for d in [(-7 : Float), 8] do
    let eye := body + ⟨s * 3 + d, -size.y / 2 - 1⟩
    circle eye 6.5 frogSkin
    circle eye 4.5 paper
    if stance.smiling then circle (eye + ⟨s * 1.5, 0⟩) 2.4 ink else segment (eye + ⟨-2, 0⟩) (eye + ⟨2, 0⟩) 1.6 ink

def stretchedBy (fx : Effects) : Float := Id.run do
  let mut out := 0
  for (way, age) in fx.stretch do
    let k := 1 - age.val.fastFloat / 14
    out := way * k * k
  return out

def drawFrog (frog : Frog) (fx : Effects) (clock : Nat) : Draw Unit :=
  let k := stretchedBy fx
  let size : Vec2 := ⟨31 - 5 * k, 24 + 7 * k⟩
  let legs : Float := match frog with
    | .standing s => if s.run.abs > 0.5 then 2 + 3 * (clock.fastFloat * 0.45).sin.abs else 1 + 0.6 * (clock.fastFloat * 0.07).sin
    | .rising _ => 7
    | .falling _ => 4
  drawFrogBody frog.pos frog.facing { size, legs }

def flatten : Change := .slide .zero ⟨0, 26⟩ ++ .fade 1 0
def soar : Change := .slide .zero ⟨0, -34⟩ ++ .grow 1 1.5 ++ .fade 1 0

def dustAt (foot : Vec2) : Spray 18 :=
  { origin := foot + ⟨0, -3⟩, count := 9, size := ⟨3, 7⟩, reach := ⟨8, 34⟩, apart := 8, shortest := 9
    change := .slide .zero ⟨0, -8⟩ ++ .grow 0.6 1.5 ++ .fade 0.8 0, look := fun g => circle g.pos g.size paper }

def Species.color : Species → Color | .ladybug => Game.ladybug | .hopper => Game.hopper

def splashOf (b : Squashed) : Spray 24 :=
  { origin := b.pos, count := 12, size := ⟨2.5, 5.5⟩, reach := ⟨16, 64⟩, flight := .falling ⟨2, 5.5⟩ 0.36, shortest := 14
    change := .fade 2.5 0, look := fun g => circle g.pos g.size (g.among b.species.color #[b.species.color, ink]) }

def faintPath (age : Fin steps) : Vec2 := let t := age.val.fastFloat; ⟨0, -7 * t + 0.22 * t * t⟩

def drawTrip (t : Trip) (fx : Effects) (frog : Draw Unit) : Draw Unit := do
  let course := t.course.course
  let onScreen (p : Vec2) : Bool := fx.eye.sees p 80
  drawSky fx.eye t.clock
  through fx.eye do
    if onScreen course.goal.center then drawPond course.goal t.clock
    drawField course.field fx.eye
    for l in course.field.lifts do drawLift l t.clock
    let blooming (bud : Spot) : Option Float := Id.run do
      let mut out := none
      for (spot, age) in fx.blooms do if spot = bud then out := some (min 1 (age.val.fastFloat / 18))
      return out
    for bud in course.buds do drawBud bud ((blooming bud).getD (if bud.x ≤ t.home.x then 1 else 0))
    for d in t.drops do if onScreen d.center then drawDrop d.center (t.clock.fastFloat * 0.08 + d.x.fastFloat)
    for (d, age) in fx.gathered do posed (soar.during age .slowDown) d.center do drawDrop d.center 0
    for b in t.bugs do if onScreen b.pos then drawBug b
    for (b, age) in fx.squashed do posed (flatten.during age .speedUp) b.pos do box (b.pos + ⟨0, 7⟩) ⟨36, 9⟩ b.species.color 4
    fx.squashed.spray fun b => [splashOf b]
    fx.dust.spray fun p => [dustAt p]
    frog
    for (p, age) in fx.fainted do drawFrogBody (p + faintPath age) t.frog.facing { size := ⟨32, 22⟩, legs := 6, smiling := false }

def dance (left : Pos) : Vec2 := ⟨0, -26 * (left.val.fastFloat * 0.16).sin.abs⟩

def drawHome : Draw Unit := do
  drawSky { focus := ⟨500, 270⟩, zoom } 0
  rect ⟨0, 500⟩ ⟨960, 40⟩ grass

def drawWorld (w : World) : Draw Unit := do
  clear sky
  match w.phase with
  | .choosing c => drawHome; (c.screen w.records).draw
  | .playing p => drawTrip p.trip w.effects (drawFrog p.trip.frog w.effects p.trip.clock); p.screen.draw
  | .fainted f => drawTrip f.trip w.effects (pure ())
  | .arrived a =>
    let frog := a.trip.frog
    drawTrip a.trip w.effects do drawFrogBody (frog.pos + dance a.left) frog.facing { size := ⟨30, 26⟩, legs := 4 }
    text "池についた！" ⟨480, 170⟩ 54 leaf
  | .cleared c => drawHome; c.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.day (drawWorld w)
end Game
