import Game.World
import Game.Screen
namespace Game
open Igata Draw

variable [Tuning]

def onScreen [Located α] (eye : Vec2) (a : α) : Bool :=
  let p := Located.pos a
  (p.x - eye.x).abs < 500 / zoom.val && (p.y - eye.y).abs < 290 / zoom.val

def drawGround (eye : Vec2) : Draw Unit := do
  let gap := 80
  let x0 := (eye.x / gap).floor * gap; let y0 := (eye.y / gap).floor * gap
  let n := (7 / zoom.val).toUInt32.toNat + 1
  for i in [0:2 * n + 1] do
    for j in [0:n + 2] do
      let p : Vec2 := ⟨x0 + (i.fastFloat - n.fastFloat) * gap, y0 + (j.fastFloat - (n.fastFloat + 1) / 2) * gap⟩
      box p ⟨3, 3⟩ 0x2a3654 1

def ailmentTint [Victim α] (a : α) (base : Color) : Color :=
  if Burnable.burning a then base.mix 0xff7b00 0.6
  else if Freezable.frozen a then base.mix ice 0.6
  else if Poisonable.poisoned a then base.mix toxic 0.55
  else base

def foeTint (e : Enemy.Alive) (lit : Bool) (base : Color) : Color := if lit then paper else ailmentTint e base

def drawBody (pos : Vec2) (body : Body) (face : Float) (tint : Color → Color) : Draw Unit := do
  match body with
  | .grunt =>
    circle pos 11 (tint foeColor)
    circle (pos + Vec2.polar 4 face) 3.5 ink
  | .swift =>
    polygon 3 pos 13 (tint 0xff9f1c) face
  | .brute act =>
    match act with
    | .windup w =>
      let k := 1 - w.left.val.fastFloat / 36
      box pos ⟨34 - 6 * k, 34 + 6 * k⟩ (tint 0xd7263d) 6 face
    | .dash d => box pos ⟨46, 26⟩ (tint 0xff3b3b) 8 d.dir.angle
    | .rest _ => box pos ⟨32, 32⟩ (tint 0x7b3b52) 6 face
    | .approach _ => box pos ⟨34, 34⟩ (tint 0xa4243b) 6 face
    circle (pos + Vec2.polar 7 face) 5 ink
  | .spitter spit =>
    let swell := match spit with | .swell s => 1 - s.left.val.fastFloat / 30 | .prowl _ => 0
    circle pos (13 + 7 * swell) (tint 0x6a994e)
    circle (pos + Vec2.polar (8 + 5 * swell) face) (4 + 3 * swell) ink
  | .mender =>
    circle pos 13 (tint 0xe8f1f2)
    box pos ⟨14, 4⟩ rose
    box pos ⟨4, 14⟩ rose
  | .bomb =>
    circle pos 13 (tint 0x3d405b)
    circle (pos + ⟨0, -13⟩) 4 gold

def drawOmen (e : Enemy.Alive) : Draw Unit :=
  match e.body with
  | .brute (.windup w) => segment e.pos (e.pos + w.aim * (156 * (1 - w.left.val.fastFloat / 36))) 22 (rose.fade 0.22)
  | _ => pure ()

def drawFoe (hero : Vec2) (e : Enemy.Alive) (lit : Bool) : Draw Unit := do
  drawOmen e
  drawBody e.pos e.body (hero - e.pos).angle (foeTint e lit)

def drawFuse (f : Fuse) : Draw Unit := circle f.pos (12 + f.left.val.fastFloat) (gold.fade 0.7)

def drawSpear (s : Spear names) : Draw Unit := segment (s.pos - s.dir * (22 : Float)) (s.pos + s.dir * (22 : Float)) 6 paper

def collapse : Change := .grow 1.3 0.3 ++ .fade 1 0
def ringOut : Change := .grow 0.3 1.3 ++ .fade 1 0
def shardOut (goal : Vec2) : Change := .slide .zero goal ++ .grow 1 0

def drawDying (hero : Vec2) (d : Enemy.Fallen) (age : Fin steps) : Draw Unit := do
  let r := match d.was with | .brute _ => 34 | .spitter _ => 24 | .bomb => 26 | _ => 18
  posed (collapse.during age .speedUp) d.pos do drawBody d.pos d.was (hero - d.pos).angle fun _ => paper
  posed (ringOut.during age .slowDown) d.pos do circle d.pos r paper 4
  for i in [0:5] do
    let goal := Vec2.polar (r * 1.6) (i.fastFloat * 1.2566 + d.pos.x)
    posed ((shardOut goal).during age .slowDown) d.pos do circle d.pos 4 rose

def drawShot (s : Shot names) : Draw Unit := do
  let c := if s.hit.chill then ice else if s.hit.venom > 0 then toxic else gold
  segment (s.pos - s.dir * (14 : Float)) s.pos 4 (c.fade 0.35)
  circle s.pos 5 c

def drawPool (p : Pool) : Draw Unit := do
  let k := min 1 (p.left.val.fastFloat / 60)
  circle p.pos poolRadius (toxic.fade (0.22 * k))
  circle p.pos (poolRadius * 0.7) (toxic.fade (0.18 * k))

def drawGlob (g : Glob) : Draw Unit := do
  segment (g.pos - g.dir * (12 : Float)) g.pos 8 (toxic.fade 0.3)
  circle g.pos 7 toxic

def remaining (age : Fin steps) : Float := (steps - age.val).fastFloat / steps.fastFloat

def drawGlow (glow : Glow) (age : Fin steps) : Draw Unit := do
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
  circle (h.pos + ⟨0, 13⟩) 10 (ink.fade 0.5)
  unless blink do
    circle h.pos 13 (ailmentTint h heroColor)
    circle (h.pos + h.facing * (5 : Float) + ⟨0, -2⟩) 4 ink
  let n := h.arsenal.blades.val
  for i in [0:n] do
    let p := h.pos + Vec2.polar 78 (b.clock.fastFloat * 0.07 + i.fastFloat * 6.2832 / n.fastFloat)
    polygon 4 p 15 paper (b.clock.fastFloat * 0.3)
    circle p 5 mint

def drawBattle (b : Battle) (fx : Effects) : Draw Unit := do
  let eye := b.hero.pos
  camera eye zoom
  drawGround eye
  for p in b.props.pools do drawPool p
  for g in b.props.gems do
    if onScreen eye g then polygon 4 g.pos (if g.worth.val > 1 then 9 else 5) (if g.worth.val > 1 then gold else mint) (b.clock.fastFloat * 0.04)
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

def drawBar (p : Vec2) (w k : Float) (c : Color) : Draw Unit := do
  rect p ⟨w, 10⟩ (paper.fade 0.15) 5
  if k > 0 then rect p ⟨max 10 (w * k), 10⟩ c 5

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n

def drawHud (b : Battle) : Draw Unit := do
  screen
  let h := b.hero
  drawBar ⟨20, 18⟩ 220 (h.health.now.val.fastFloat / h.health.max.val.fastFloat) rose
  drawBar ⟨20, 34⟩ 220 (h.xp.fastFloat / h.xpToNext.fastFloat) mint
  text s!"レベル {h.level.val}" ⟨20, 60⟩ 16 paper .left
  let s := b.clock / 60
  text s!"{s / 60}:{twoDigits (s % 60)}" ⟨480, 28⟩ 26 paper
  text s!"たおした数 {b.kills}" ⟨940, 24⟩ 16 paper .right
  text s!"敵 {b.names.size}  弾 {b.props.shots.size}" ⟨940, 46⟩ 13 (paper.fade 0.6) .right

def drawWorld (w : World) : Draw Unit := do
  clear ground
  match w.phase with
  | .title s =>
    screen
    for i in [0:12] do
      circle (center + Vec2.polar 190 (i.fastFloat * 0.5236)) 10 (foeColor.fade 0.8)
    circle center 26 heroColor
    s.screen.draw
  | .playing s => drawBattle s.battle w.effects; drawHud s.battle
  | .dealing s =>
    drawBattle s.battle w.effects; drawHud s.battle
    posed (dim.pose s.age.val) center do rect .zero ⟨960, 540⟩ (ink.fade 0.7)
    s.screen.draw
  | .choosing s =>
    drawBattle s.battle w.effects; drawHud s.battle
    rect .zero ⟨960, 540⟩ (ink.fade 0.7)
    (s.screen (unfold.pose w.effects.detail.steps)).draw
  | .over s =>
    drawBattle s.battle w.effects; drawHud s.battle
    rect .zero ⟨960, 540⟩ (ink.fade 0.7)
    text "ちからつきた" ⟨480, 220⟩ 48 rose
    text s!"たおした数 {s.battle.kills}" ⟨480, 290⟩ 24 paper
    text "Enterか、クリックでもどる" ⟨480, 340⟩ 18 gold

@[export game_draw] def look [Tuning] (w : World) : FloatArray := render (drawWorld w)
end Game
