import Game.World
import Game.Screen
import Game.Pictures
namespace Game
open Igata Draw

variable [Tuning]

def eyeOn (hero : Vec2) : Camera := { focus := hero, zoom }
def onScreen [Located α] (eye : Vec2) (a : α) : Bool := (eyeOn eye).sees (Located.pos a) (margin := 20)

def drawGround (seen : Area) : Draw Unit := freehand do
  let gap := 80
  let first (low : Float) : Float := (low / gap).floor
  let count (length : Float) : Nat := (length / gap).toUInt32.toNat + 3
  for i in [0:count seen.size.x] do
    for j in [0:count seen.size.y] do
      box ⟨(first seen.corner.x + i.fastFloat) * gap, (first seen.corner.y + j.fastFloat - 0.5) * gap⟩ ⟨3, 3⟩ speck 1

def ailment [Victim α] (a : α) : Option Color :=
  if Burnable.burning a then some flame
  else if Freezable.frozen a then some ice
  else if Poisonable.poisoned a then some toxic
  else none

def ailmentDye : Float := 0.5

def Act.posture : Act → Posture
  | .windup w => .bracing (1 - w.left.val.fastFloat / 36)
  | .dash d => .rushing d.dir.angle
  | .rest _ => .resting
  | .approach _ => .walking

def Spit.swollen : Spit → Float | .swell s => 1 - s.left.val.fastFloat / 30 | .prowl _ => 0

def drawBody (pos : Vec2) (body : Body) (toward : Float) (flash : Option Color) (dyed : Float := 1) : Draw Unit :=
  let stand : Stand := { pos, facing := .along toward.cos, flash := flash.map (·.fade dyed) }
  let face : Face := { toward, flash }
  match body with
  | .grunt => grunt.draw stand face
  | .swift => swift.draw stand face
  | .brute act => brute.draw stand { face with posture := act.posture }
  | .spitter spit => spitter.draw { stand with scale := 1 + 0.5 * spit.swollen } { face with swell := spit.swollen }
  | .mender => mender.draw stand face
  | .bomb => bomb.draw stand face

def drawOmen (e : Enemy.Alive) : Draw Unit := freehand <|
  match e.body with
  | .brute (.windup w) => segment e.pos (e.pos + w.aim * (156 * (1 - w.left.val.fastFloat / 36))) 22 (rose.fade 0.22)
  | _ => pure ()

def drawFoe (hero : Vec2) (e : Enemy.Alive) (lit : Bool) : Draw Unit := do
  drawOmen e
  let toward := (hero - e.pos).angle
  if lit then drawBody e.pos e.body toward (some paper) else drawBody e.pos e.body toward (ailment e) ailmentDye

def drawFuse (f : Fuse) : Draw Unit := freehand do circle f.pos (12 + f.left.val.fastFloat) (gold.fade 0.7)

def drawSpear (s : Spear names) : Draw Unit := spear.draw { pos := s.pos, turn := s.dir.angle } { dir := s.dir }

def collapse : Change := .grow 1.3 0.3 ++ .fade 1 0
def ringOut : Change := .grow 0.3 1.3 ++ .fade 1 0
def shardOut (goal : Vec2) : Change := .slide .zero goal ++ .grow 1 0

def drawDying (hero : Vec2) (d : Enemy.Fallen) (age : Fin steps) : Draw Unit := do
  let r := match d.was with | .brute _ => 34 | .spitter _ => 24 | .bomb => 26 | _ => 18
  posed (collapse.during age .speedUp) d.pos do drawBody d.pos d.was (hero - d.pos).angle (some paper)
  posed (ringOut.during age .slowDown) d.pos do freehand do circle d.pos r paper 4
  for i in [0:5] do
    let goal := Vec2.polar (r * 1.6) (i.fastFloat * 1.2566 + d.pos.x)
    posed ((shardOut goal).during age .slowDown) d.pos do freehand do circle d.pos 4 rose

def drawShot (s : Shot names) : Draw Unit := do
  let (bullet, c) := if s.hit.chill then (iceBullet, ice) else if s.hit.venom > 0 then (toxicBullet, toxic) else (bullet, gold)
  freehand do segment (s.pos - s.dir * (14 : Float)) s.pos 4 (c.fade 0.35)
  bullet.draw { pos := s.pos } {}

def drawPool (p : Pool) : Draw Unit := freehand do
  let k := min 1 (p.left.val.fastFloat / 60)
  circle p.pos poolRadius (toxic.fade (0.22 * k))
  circle p.pos (poolRadius * 0.7) (toxic.fade (0.18 * k))

def drawGlob (g : Glob) : Draw Unit := do
  freehand do segment (g.pos - g.dir * (12 : Float)) g.pos 8 (toxic.fade 0.3)
  glob.draw { pos := g.pos } {}

def remaining (age : Fin steps) : Float := (steps - age.val).fastFloat / steps.fastFloat

def drawGlow (glow : Glow) (age : Fin steps) : Draw Unit := freehand do
  let k := remaining age
  match glow with
  | .bolt path =>
    for (p, q) in path.zip (path.extract 1 path.size) do
      segment p q (8 * k) (ice.fade (0.4 * k))
      segment p q 2 (paper.fade k)
  | .wave p reach => circle p (reach * (1.1 - k)) (ice.fade k) (8 * k)
  | .burst p =>
    circle p (burstRadius * (1.1 - 0.5 * k)) (gold.fade (0.6 * k))
    circle p (burstRadius * 0.5) (rose.fade k)
  | .mend p => circle p (mendRadius * (1 - 0.3 * k)) (mint.fade (0.6 * k)) 3

def drawPop (p : Pop) (age : Fin steps) : Draw Unit :=
  text (toString p.amount) (p.origin + ⟨0, -14 - 0.6 * age.val.fastFloat⟩) 15 (paper.fade (1.4 * remaining age))

def drawHero (b : Battle) : Draw Unit := do
  let h := b.hero
  let blink := match h.guard with | some g => g.val / 4 % 2 == 1 | none => false
  freehand do circle (h.pos + ⟨0, 13⟩) 10 (ink.fade 0.5)
  unless blink do
    hero.draw { pos := h.pos, facing := .along h.facing.x, flash := (ailment h).map (·.fade ailmentDye) } { toward := h.facing.angle, flash := ailment h }
  let n := h.arsenal.blades.val
  for i in [0:n] do
    let p := h.pos + Vec2.polar 78 (b.clock.fastFloat * 0.07 + i.fastFloat * 6.2832 / n.fastFloat)
    let angle := b.clock.fastFloat * 0.3
    blade.draw { pos := p, turn := angle } { angle }

def drawBattle (b : Battle) (fx : Effects) : Draw Unit := do
  let eye := b.hero.pos
  through (eyeOn eye) do
    drawGround (eyeOn eye).shown
    for p in b.props.pools do drawPool p
    for g in b.props.gems do
      if onScreen eye g then (if g.worth.val > 1 then bigGem else gem).draw { pos := g.pos } { angle := b.clock.fastFloat * 0.04 }
    for (d, age) in fx.dying do
      if onScreen eye d then drawDying eye d age
    let flash := fx.flash.lit b.names
    b.foes.forEach fun r e => do
      if onScreen eye e then drawFoe eye e (flash.get r).isSome
    drawHero b
    for s in b.props.shots do drawShot s
    for g in b.props.globs do drawGlob g
    for s in b.props.spears do drawSpear s
    for f in b.props.fuses do drawFuse f
    for (glow, age) in fx.glows do drawGlow glow age
    for (p, age) in fx.pops do drawPop p age

def drawBar (p : Vec2) (w k : Float) (c : Color) : Draw Unit := freehand do
  rect p ⟨w, 10⟩ (paper.fade 0.15) 5
  if k > 0 then rect p ⟨max 10 (w * k), 10⟩ c 5

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n

def drawHud (b : Battle) : Draw Unit := do
  let h := b.hero
  drawBar ⟨20, 18⟩ 220 (h.health.now.val.fastFloat / h.health.max.val.fastFloat) rose
  drawBar ⟨20, 34⟩ 220 (h.xp.fastFloat / h.xpToNext.fastFloat) mint
  text s!"レベル {h.level.val}" ⟨20, 60⟩ 16 paper .left
  let s := b.clock / 60
  text s!"{s / 60}:{twoDigits (s % 60)}" ⟨480, 28⟩ 26 paper
  text s!"たおした数 {b.kills}" ⟨940, 24⟩ 16 paper .right
  text s!"敵 {b.names.size}  弾 {b.props.shots.size}" ⟨940, 46⟩ 13 (paper.fade 0.6) .right

def drawTitle : Draw Unit := freehand do
  for i in [0:12] do circle (center + Vec2.polar 190 (i.fastFloat * 0.5236)) 10 (berry.fade 0.8)
  circle center 26 mint

def drawVeil : Draw Unit := freehand do rect .zero ⟨960, 540⟩ (ink.fade 0.7)

def drawWorld (w : World) : Draw Unit := do
  clear ground
  match w.phase with
  | .title s =>
    drawTitle
    s.screen.draw
  | .playing s => drawBattle s.battle w.effects; drawHud s.battle
  | .dealing s =>
    drawBattle s.battle w.effects; drawHud s.battle
    posed (dim.pose s.age.val) center do drawVeil
    s.screen.draw
  | .choosing s =>
    drawBattle s.battle w.effects; drawHud s.battle
    drawVeil
    (s.screen (unfold.pose w.effects.detail.steps)).draw
  | .over s =>
    drawBattle s.battle w.effects; drawHud s.battle
    drawVeil
    s.screen.draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn Theme.night (drawWorld w)
end Game
