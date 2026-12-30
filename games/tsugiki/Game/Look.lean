import Game.Move
import Game.Screen
import Game.Strike
import Game.Pictures
namespace Game
open Igata Draw

variable [Tuning]

def eyeOn (hero : Vec2) : Camera := { focus := hero + ⟨60, 0⟩, zoom }

def drawGround (seen : Area) : Draw Unit := freehand do
  let gap := 80
  let first (low : Float) : Float := (low / gap).floor
  let count (length : Float) : Nat := (length / gap).toUInt32.toNat + 3
  for i in [0:count seen.size.x] do
    for j in [0:count seen.size.y] do
      let p : Vec2 := ⟨(first seen.corner.x + i.fastFloat) * gap, (first seen.corner.y + j.fastFloat - 0.5) * gap⟩
      segment p (p + ⟨3, -7⟩) 2 grass
      segment p (p + ⟨-3, -5⟩) 2 grass

def drawSecret (pos : Vec2) (radius : Float) : Draw Unit := secret.draw { pos, scale := radius / ({} : Rounded).radius } { radius }

def bodyPicture : Body → Picture Face | .grunt => grunt | .swift => swift | .brute => brute

def drawBody (pos : Vec2) (body : Body) (toward : Float) (flash : Option Color) : Draw Unit :=
  (bodyPicture body).draw { pos, facing := .along toward.cos, flash } { toward, flash }

def drawFoe (hero : Vec2) (clock : Nat) (e : Enemy.Alive) (lit : Bool) : Draw Unit := do
  if e.cargo.isSome then
    freehand do circle e.pos (34 + 3 * (clock.fastFloat * 0.1).sin) (bloomed.fade 0.35)
    drawBody e.pos e.body (hero - e.pos).angle (if lit then paper else e.body.color)
    drawSecret (e.pos + ⟨0, -34⟩) 13
  else drawBody e.pos e.body (hero - e.pos).angle (if lit then paper else e.body.color)

def collapse : Change := .grow 1.3 0.3 ++ .fade 1 0
def ringOut : Change := .grow 0.3 1.4 ++ .fade 1 0

def drawDying (hero : Vec2) (d : Enemy.Fallen) (age : Fin steps) : Draw Unit := do
  posed (collapse.during age .speedUp) d.pos do drawBody d.pos d.was (hero - d.pos).angle (some paper)
  posed (ringOut.during age .slowDown) d.pos do freehand do circle d.pos (d.was.radius * 1.6) paper 3

def remaining (age : Fin steps) : Float := (steps - age.val).fastFloat / steps.fastFloat

def drawGlow (glow : Glow) (age : Fin steps) : Draw Unit := freehand do
  let k := remaining age
  match glow with
  | .bolt path =>
    for (p, q) in path.zip (path.extract 1 path.size) do
      segment p q (8 * k) (spark.fade (0.4 * k))
      segment p q 2 (paper.fade k)
  | .wave p reach => circle p (reach * (1.1 - k)) (spark.fade k) (8 * k)
  | .blast p reach => circle p (reach * (1.1 - 0.5 * k)) (ember.fade (0.35 * k))

def drawPop (p : Pop) (age : Fin steps) : Draw Unit :=
  text (shortNumber p.amount) (p.origin + ⟨0, -14 - 0.7 * age.val.fastFloat⟩) 14 (paper.fade (1.2 * remaining age))

def drawHero (b : Battle) (a : Arsenal) : Draw Unit := do
  let h := b.hero
  let blink := match h.guard with | some g => g.val / 4 % 2 == 1 | none => false
  freehand do circle (h.pos + ⟨0, 13⟩) 10 (ink.fade 0.5)
  unless blink do
    hero.draw { pos := h.pos, facing := .along h.facing.x } { toward := h.facing.angle }
  for i in [0:a.blades] do
    let angle := b.clock.fastFloat * 0.3
    blade.draw { pos := bladePosition h a.blades b.clock i, turn := angle } { angle }

def drawPointer (hero goal : Vec2) (color : Color) : Draw Unit := freehand do
  let place := (eyeOn hero).toScreen goal
  unless 0 < place.x && place.x < canopyEdge && 0 < place.y && place.y < screenH do
    let dir := (goal - hero).unit
    polygon 3 (⟨canopyEdge / 2, 270⟩ + ⟨dir.x * 370, dir.y * 240⟩) 12 color dir.angle

def drawBattle (b : Battle) (fx : Effects) : Draw Unit := do
  let hero := b.hero.pos
  let eye := eyeOn hero
  let a := b.canopy.arsenal
  through eye do
    drawGround eye.shown
    for g in b.props.gems do
      if eye.sees g.pos 20 then (if g.worth.val > 1 then bigGem else gem).draw { pos := g.pos } { angle := b.clock.fastFloat * 0.04 }
    for f in b.props.fruits do fruit.draw { pos := f.pos } {}
    for (d, age) in fx.dying do
      if eye.sees d.pos 20 then drawDying hero d age
    let flash := fx.flash.lit b.names
    b.foes.forEach fun r e => do
      if eye.sees e.pos 40 then drawFoe hero b.clock e (flash.get r).isSome
    for (glow, age) in fx.glows do drawGlow glow age
    drawHero b a
    for s in b.props.shots do
      freehand do segment (s.pos - s.dir * (14 : Float)) s.pos 4 (steel.fade 0.35)
      bullet.draw { pos := s.pos } {}
    for l in b.props.loots do
      freehand do circle l.pos (24 + 4 * (b.clock.fastFloat * 0.12).sin) (bloomed.fade 0.4)
      drawSecret l.pos 15
    for (p, age) in fx.pops do drawPop p age
  for f in b.props.fruits do drawPointer hero f.pos fruitRed
  for l in b.props.loots do drawPointer hero l.pos bloomed

def bloomIn : Motion := Change.grow 1.7 1 ++ .fade 0 1 |>.over 10 .slowDown

def drawNews (fx : Effects) : Draw Unit := do
  let mut line : Nat := 0
  for (bloom, age) in fx.blooms do
    let center : Vec2 := ⟨402, 130 + 34 * line.fastFloat⟩
    let words := s!"{bloom.skill.emblem} {bloom.skill.label}" ++ if bloom.times > 1 then s!" ×{bloom.times}" else ""
    posed (bloomIn.pose age.val) center do text words center 28 (bloomed.fade (min 1 (3 * remaining age)))
    line := line + 1
  let mut height : Float := 470
  for (_, age) in fx.loots do
    drawSecret ⟨320, height⟩ 12
    text "スキルを手に入れた" ⟨342, height⟩ 17 (paper.fade (min 1 (3 * remaining age))) .left
    height := height - 30

def drawHud (b : Battle) : Draw Unit := do
  let h := b.hero.health
  let k := h.now.val.fastFloat / h.max.val.fastFloat
  freehand do
    rect ⟨16, 16⟩ ⟨200, 14⟩ (ink.fade 0.6) 7
    rect ⟨16, 16⟩ ⟨max 14 (200 * k), 14⟩ blood 7
  text s!"{h.now.val} / {h.max.val}" ⟨116, 24⟩ 12 paper
  text (clockText b.clock) ⟨402, 28⟩ 28 paper
  text s!"{shortNumber b.kills}体" ⟨790, 26⟩ 18 paper .right
  text b.canopy.arsenal.words ⟨16, 46⟩ 13 mist .left
  drawCanopy b.canopy

def drawWorld (w : World) : Draw Unit := do
  clear ground
  match w.phase with
  | .tending t => (t.screen w.kept).draw
  | .running r =>
    drawBattle r.battle w.effects; drawHud r.battle; drawNews w.effects
    r.screen.draw
  | .over o =>
    drawBattle o.battle w.effects; drawHud o.battle
    freehand do rect .zero ⟨960, 540⟩ (ink.fade 0.75)
    (o.screen w.kept).draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.endesga32 (drawWorld w)
end Game
