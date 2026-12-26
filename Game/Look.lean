import Game.World
namespace Game
open Igata Draw

def ink : Color := 0x0d1321
def gold : Color := 0xffd166
def mint : Color := 0x5eead4
def rose : Color := 0xff6b81
def ice : Color := 0x9bdcff
def toxic : Color := 0x9be564
def paper : Color := 0xf4f1e8

def onScreen [Located α] (t : Tuning) (eye : Vec2) (a : α) : Bool :=
  let p := Located.pos a
  (p.x - eye.x).abs < 500 / t.zoom.val && (p.y - eye.y).abs < 290 / t.zoom.val

def drawGround (t : Tuning) (eye : Vec2) : Draw Unit := do
  let gap := 80
  let x0 := (eye.x / gap).floor * gap; let y0 := (eye.y / gap).floor * gap
  let n := (7 / t.zoom.val).toUInt32.toNat + 1
  for i in [0:2 * n + 1] do
    for j in [0:n + 2] do
      let p : Vec2 := ⟨x0 + (i.float - n.float) * gap, y0 + (j.float - (n.float + 1) / 2) * gap⟩
      box p ⟨3, 3⟩ 0x2a3654 1

def ailmentTint [Victim α] (a : α) (base : Color) : Color :=
  if Burnable.burning a then base.mix 0xff7b00 0.6
  else if Freezable.frozen a then base.mix ice 0.6
  else if Poisonable.poisoned a then base.mix toxic 0.55
  else base

def foeTint (e : Enemy.Alive) (base : Color) : Color := if e.flash > 0 then paper else ailmentTint e base

def drawFoe (t : Tuning) (hero : Vec2) (e : Enemy.Alive) : Draw Unit := do
  let face := (hero - e.pos).angle
  match e.body with
  | .grunt =>
    circle e.pos 11 (foeTint e t.foeColor)
    circle (e.pos + Vec2.polar 4 face) 3.5 ink
  | .swift =>
    polygon 3 e.pos 13 (foeTint e 0xff9f1c) face
  | .brute act =>
    match act with
    | .windup w =>
      let k := 1 - w.left.val.float / 36
      segment e.pos (e.pos + w.aim * (156 * k)) 22 (rose.fade 0.22)
      box e.pos ⟨34 - 6 * k, 34 + 6 * k⟩ (foeTint e 0xd7263d) 6 face
    | .dash d => box e.pos ⟨46, 26⟩ (foeTint e 0xff3b3b) 8 d.dir.angle
    | .rest _ => box e.pos ⟨32, 32⟩ (foeTint e 0x7b3b52) 6 face
    | .approach _ => box e.pos ⟨34, 34⟩ (foeTint e 0xa4243b) 6 face
    circle (e.pos + Vec2.polar 7 face) 5 ink
  | .spitter spit =>
    let swell := match spit with | .swell s => 1 - s.left.val.float / 30 | .prowl _ => 0
    circle e.pos (13 + 7 * swell) (foeTint e 0x6a994e)
    circle (e.pos + Vec2.polar (8 + 5 * swell) face) (4 + 3 * swell) ink
  | .mender =>
    circle e.pos 13 (foeTint e 0xe8f1f2)
    box e.pos ⟨14, 4⟩ rose
    box e.pos ⟨4, 14⟩ rose
  | .bomb =>
    circle e.pos 13 (foeTint e 0x3d405b)
    circle (e.pos + ⟨0, -13⟩) 4 gold

def drawFuse (f : Fuse) : Draw Unit := circle f.pos (12 + f.left.val.float) (gold.fade 0.7)

def drawSpear (s : Spear names) : Draw Unit := segment (s.pos - s.dir * (22 : Float)) (s.pos + s.dir * (22 : Float)) 6 paper

def drawDying (d : Enemy.Dying) : Draw Unit := do
  let k := d.left.val.float / 16
  let r := match d.was with | .brute _ => 34 | .spitter _ => 24 | .bomb => 26 | _ => 18
  circle d.pos (r * (1.3 - k)) (paper.fade k) (5 * k)
  for i in [0:5] do
    let a := i.float * 1.2566 + d.pos.x
    circle (d.pos + Vec2.polar (r * 1.6 * (1 - k)) a) (4 * k) (rose.fade k)

def drawShot (s : Shot names) : Draw Unit := do
  let c := if s.hit.chill then ice else if s.hit.venom > 0 then toxic else gold
  segment (s.pos - s.dir * (14 : Float)) s.pos 4 (c.fade 0.35)
  circle s.pos 5 c

def drawPool (p : Pool) : Draw Unit := do
  let k := min 1 (p.left.val.float / 60)
  circle p.pos poolRadius (toxic.fade (0.22 * k))
  circle p.pos (poolRadius * 0.7) (toxic.fade (0.18 * k))

def drawGlob (g : Glob) : Draw Unit := do
  segment (g.pos - g.dir * (12 : Float)) g.pos 8 (toxic.fade 0.3)
  circle g.pos 7 toxic

def drawGlow (a : Afterglow) : Draw Unit := do
  let k := a.left.val.float / 14
  match a.glow with
  | .bolt path =>
    for (p, q) in path.zip (path.extract 1 path.size) do
      segment p q (8 * k) (ice.fade (0.4 * k))
      segment p q 2 (paper.fade k)
  | .wave p reach => circle p (reach * (1.1 - k)) (ice.fade k) (8 * k)
  | .burst p =>
    circle p (burstRadius * (1.1 - 0.5 * k)) (gold.fade (0.6 * k))
    circle p (burstRadius * 0.5) (rose.fade k)
  | .mend p => circle p (mendRadius * (1 - 0.3 * k)) (mint.fade (0.6 * k)) 3

def drawHero (t : Tuning) (b : Battle) : Draw Unit := do
  let h := b.hero
  let blink := match h.guard with | some g => g.val / 4 % 2 == 1 | none => false
  circle (h.pos + ⟨0, 13⟩) 10 (ink.fade 0.5)
  unless blink do
    circle h.pos 13 (ailmentTint h t.heroColor)
    circle (h.pos + h.facing * (5 : Float) + ⟨0, -2⟩) 4 ink
  let n := h.arsenal.blades.val
  for i in [0:n] do
    let p := h.pos + Vec2.polar 78 (b.clock.float * 0.07 + i.float * 6.2832 / n.float)
    polygon 4 p 15 paper (b.clock.float * 0.3)
    circle p 5 mint

def drawBattle (t : Tuning) (b : Battle) : Draw Unit := do
  let eye := b.hero.pos
  camera eye t.zoom
  drawGround t eye
  for p in b.props.pools do drawPool p
  for g in b.props.gems do
    if onScreen t eye g then polygon 4 g.pos (if g.worth.val > 1 then 9 else 5) (if g.worth.val > 1 then gold else mint) (b.clock.float * 0.04)
  for d in b.props.dying do
    if onScreen t eye d then drawDying d
  for e in b.foes.items do
    if onScreen t eye e then drawFoe t eye e
  drawHero t b
  for s in b.props.shots do drawShot s
  for g in b.props.globs do drawGlob g
  for s in b.props.spears do drawSpear s
  for f in b.props.fuses do drawFuse f
  for z in b.props.glows do drawGlow z
  for p in b.props.pops do
    text (toString p.amount) p.pos 15 (paper.fade (p.left.val.float / 20))

def drawBar (p : Vec2) (w k : Float) (c : Color) : Draw Unit := do
  rect p ⟨w, 10⟩ (paper.fade 0.15) 5
  if k > 0 then rect p ⟨max 10 (w * k), 10⟩ c 5

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n

def drawHud (b : Battle) : Draw Unit := do
  screen
  let h := b.hero
  drawBar ⟨20, 18⟩ 220 (h.health.now.val.float / h.health.max.val.float) rose
  drawBar ⟨20, 34⟩ 220 (h.xp.float / h.xpToNext.float) mint
  text s!"レベル {h.level.val}" ⟨20, 60⟩ 16 paper .left
  let s := b.clock / 60
  text s!"{s / 60}:{twoDigits (s % 60)}" ⟨480, 28⟩ 26 paper
  text s!"たおした数 {b.kills}" ⟨940, 24⟩ 16 paper .right
  text s!"敵 {b.names.size}  弾 {b.props.shots.size}" ⟨940, 46⟩ 13 (paper.fade 0.6) .right

def drawOffers (o : Offers) : Draw Unit := do
  rect .zero ⟨960, 540⟩ (ink.fade 0.7)
  text "強化をえらぶ" ⟨480, 150⟩ 34 gold
  for (u, i) in [o.a, o.b, o.c].zipIdx do
    let p : Vec2 := ⟨240 + i.float * 240, 280⟩
    box p ⟨210, 130⟩ 0x24304f 14
    box p ⟨210, 130⟩ mint 14 (outline := 2)
    text (toString (i + 1)) (p + ⟨0, -34⟩) 22 mint
    text u.label (p + ⟨0, 12⟩) 22 paper

def drawWorld (t : Tuning) (w : World) : Draw Unit := do
  clear t.ground
  match w.phase with
  | .title _ =>
    screen
    for i in [0:12] do
      circle (center + Vec2.polar 190 (i.float * 0.5236)) 10 (t.foeColor.fade 0.8)
    circle center 26 t.heroColor
    text "むれ" (center + ⟨0, -90⟩) 64 paper
    text "Enterか、クリックではじめる" (center + ⟨0, 100⟩) 20 gold
  | .playing s => drawBattle t s.battle; drawHud s.battle
  | .choosing s => drawBattle t s.battle; drawHud s.battle; drawOffers s.offers
  | .over s =>
    drawBattle t s.battle; drawHud s.battle
    rect .zero ⟨960, 540⟩ (ink.fade 0.7)
    text "ちからつきた" ⟨480, 220⟩ 48 rose
    text s!"たおした数 {s.battle.kills}" ⟨480, 290⟩ 24 paper
    text "Enterか、クリックでもどる" ⟨480, 340⟩ 18 gold

@[export game_draw] def look (t : Tuning) (w : World) : FloatArray := render (drawWorld t w)
end Game
