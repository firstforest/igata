import Game.World
import Game.Screen
import Game.Pictures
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
      freehand do circle ⟨k * gap, 640 - size * 0.35⟩ size c

def drawClouds (eye : Camera) (clock : Nat) : Draw Unit := do
  let view := farther eye 0.08
  through view do
    let drift := clock.fastFloat * 0.15
    let first := ((view.focus.x + drift) / 330).floor - 2
    for i in [0:5] do
      let k := first + i.fastFloat
      let p : Vec2 := ⟨k * 330 - drift, 90 + 40 * (k * 1.7).sin⟩
      cloud.draw { pos := p } {}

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
    if bare then grassySoil.draw { pos := p } {}
    else buriedSoil.draw { pos := p } { at_ := ⟨if (x + y) % 2 = 0 then -8 else 9, if x % 3 = 0 then 8 else -6⟩ }
  | .branch => twig.draw { pos := p } {}
  | .thorn => spikes.draw { pos := p } { covered := !bare }
  | .mushroom => toadstool.draw { pos := p } {}

def drawField (field : Field) (eye : Camera) : Draw Unit := do
  let seen := eye.shown
  for x in cells seen.corner.x seen.farCorner.x do
    for y in cells seen.corner.y seen.farCorner.y do drawTile field x y

def drawDrop (p : Vec2) (sway : Float) : Draw Unit := dewdrop.draw { pos := p + ⟨0, 3 * sway.sin⟩ } {}

def drawBud (spot : Spot) (share : Float) : Draw Unit :=
  if share > 0 then flower.draw { pos := spot.center } { share } else closedBud.draw { pos := spot.center } {}

def drawPond (spot : Spot) (clock : Nat) : Draw Unit := pond.draw { pos := spot.center + ⟨0, 18⟩ } { shift := 6 * (clock.fastFloat * 0.05).sin }

def drawHopper (pos : Vec2) (side : LeftRight) (crouch : Float) : Draw Unit := grasshopper.draw { pos, facing := side } { side, crouch }

def drawBug (b : Bug) : Draw Unit :=
  match b with
  | .ladybug l => beetle.draw { pos := l.pos, facing := l.facing } { side := l.facing }
  | .hopper (.crouching c) => drawHopper c.pos c.facing 1
  | .hopper (.leaping l) => drawHopper l.pos l.facing 0

def drawFrogBody (pos : Vec2) (stance : Stance) : Draw Unit :=
  frog.draw { pos, facing := stance.side, stretch := stance.size.y / ({} : Stance).size.y } stance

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
  drawFrogBody frog.pos { side := frog.facing, size, legs }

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
    for l in course.field.lifts do raft.draw { pos := l.pos t.clock } {}
    let blooming (bud : Spot) : Option Float := Id.run do
      let mut out := none
      for (spot, age) in fx.blooms do if spot = bud then out := some (min 1 (age.val.fastFloat / 18))
      return out
    for bud in course.buds do drawBud bud ((blooming bud).getD (if bud.x ≤ t.home.x then 1 else 0))
    for d in t.drops do if onScreen d.center then drawDrop d.center (t.clock.fastFloat * 0.08 + d.x.fastFloat)
    for (d, age) in fx.gathered do posed (soar.during age .slowDown) d.center do drawDrop d.center 0
    for b in t.bugs do if onScreen b.pos then drawBug b
    for (b, age) in fx.squashed do posed (flatten.during age .speedUp) b.pos do freehand do box (b.pos + ⟨0, 7⟩) ⟨36, 9⟩ b.species.color 4
    fx.squashed.spray fun b => [splashOf b]
    fx.dust.spray fun p => [dustAt p]
    frog
    for (p, age) in fx.fainted do drawFrogBody (p + faintPath age) { side := t.frog.facing, size := ⟨32, 22⟩, legs := 6, smiling := false }

def dance (left : Pos) : Vec2 := ⟨0, -26 * (left.val.fastFloat * 0.16).sin.abs⟩

def drawHome : Draw Unit := do
  drawSky { focus := ⟨500, 270⟩, zoom } 0
  freehand do rect ⟨0, 500⟩ ⟨960, 40⟩ grass

def drawWorld (w : World) : Draw Unit := do
  clear sky
  match w.phase with
  | .choosing c => drawHome; (c.screen w.records).draw
  | .playing p => drawTrip p.trip w.effects (drawFrog p.trip.frog w.effects p.trip.clock); p.screen.draw
  | .fainted f => drawTrip f.trip w.effects (pure ())
  | .arrived a =>
    let frog := a.trip.frog
    drawTrip a.trip w.effects do drawFrogBody (frog.pos + dance a.left) { side := frog.facing, size := ⟨30, 26⟩, legs := 4 }
    text "池についた！" ⟨480, 170⟩ 54 leaf
  | .cleared c => drawHome; c.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.day (drawWorld w)
end Game
