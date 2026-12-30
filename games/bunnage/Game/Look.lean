import Game.World
import Game.Screen
import Game.Move
import Game.Pictures
namespace Game
open Igata Draw

variable [Tuning]

structure Face where
  toward : Vec2 := ⟨0, 1⟩
  dizzy : Bool := false
  stretch : Float := 1
  flash : Option Color := none

def Face.tint (f : Face) (c : Color) : Color := f.flash.getD c

def shadow (p : Vec2) (r : Float) (fade : Float := 0.22) : Draw Unit := box (p + ⟨0, r * 0.75⟩) ⟨r * 2.1, r * 0.95⟩ (ink.fade fade) (r * 0.47)

def drawEyes (p : Vec2) (gap size : Float) (f : Face) : Draw Unit := do
  for side in [(-1 : Float), 1] do
    let eye := p + ⟨side * gap, 0⟩ + f.toward * (gap * 0.45)
    if f.dizzy then
      let d := size * 0.7
      segment (eye + ⟨-d, -d⟩) (eye + ⟨d, d⟩) 2 ink
      segment (eye + ⟨-d, d⟩) (eye + ⟨d, -d⟩) 2 ink
    else
      circle eye size paper
      circle (eye + f.toward * (size * 0.4)) (size * 0.55) ink

def Species.color : Species → Color | .slime => sky | .goblin => leaf | .orc => wood | .golem => stone | .dragon => crimson

def pictureOf : Species → PictureOrShapes | .slime => slime | .goblin => goblin | .orc => orc | .golem => golem | .dragon => dragon

def sketchSpecies (p : Vec2) (s : Species) (f : Face) : Draw Unit := do
  let r := s.radius
  let skin := f.tint s.color
  match s with
  | .slime =>
    box (p + ⟨0, 2⟩) ⟨r * 2.2, r * 1.75⟩ skin (r * 0.8)
    circle (p + ⟨-5, -5⟩) 3 (paper.fade 0.7)
    drawEyes p 5 3.6 f
  | .goblin =>
    polygon 3 (p + ⟨-14, -4⟩) 9 skin 3.1416
    polygon 3 (p + ⟨14, -4⟩) 9 skin 0
    circle p r skin
    box (p + ⟨0, 9⟩) ⟨18, 8⟩ (f.tint bark) 3
    drawEyes (p + ⟨0, -2⟩) 5.5 4 f
  | .orc =>
    let dark := f.tint bark
    circle (p + ⟨-18, 5⟩) 8 dark
    circle (p + ⟨18, 5⟩) 8 dark
    circle p r skin
    drawEyes (p + ⟨0, -5⟩) 7 4.4 f
    for side in [(-1 : Float), 1] do polygon 3 (p + ⟨side * 7, 7⟩) 6 paper (-1.5708)
  | .golem =>
    let dark := f.tint stoneShade
    box (p + ⟨-29, 6⟩) ⟨17, 26⟩ dark 6
    box (p + ⟨29, 6⟩) ⟨17, 26⟩ dark 6
    box p ⟨r * 1.9, r * 1.9⟩ skin 11
    segment (p + ⟨-14, 12⟩) (p + ⟨-4, 19⟩) 3 dark
    segment (p + ⟨12, -21⟩) (p + ⟨18, -10⟩) 3 dark
    for side in [(-1 : Float), 1] do box (p + ⟨side * 10, -4⟩ + f.toward * (4 : Float)) ⟨10, 7⟩ (if f.dizzy then dark else sun) 2
  | .dragon =>
    let dark := f.tint crimsonShade
    for side in [(-1 : Float), 1] do
      polygon 3 (p + ⟨side * 44, -14⟩) 32 dark (if side < 0 then 3.6 else -0.45)
      polygon 3 (p + ⟨side * 19, -40⟩) 13 sun (-1.5708)
    let tail := p - f.toward * (r * 0.9)
    segment p (tail - f.toward * (22 : Float)) 16 dark
    circle p r skin
    circle (p + f.toward * (12 : Float) + ⟨0, 8⟩) (r * 0.55) (f.tint amber)
    drawEyes (p + ⟨0, -10⟩) 14 8 f
    for side in [(-1 : Float), 1] do circle (p + f.toward * (18 : Float) + ⟨side * 6, 6⟩) 2.6 ink

def drawSpecies (p : Vec2) (s : Species) (f : Face) : Draw Unit :=
  let r := s.radius
  (pictureOf s).draw { foot := p + ⟨0, r⟩, height := r * 2.4, facing := .along f.toward.x, stretch := f.stretch, turn := if f.dizzy then 0.3 else 0, flash := f.flash } do sketchSpecies p s f

def drawThing (p : Vec2) (t : Thing) (tint : Color → Color := id) (spin : Float := 0) : Draw Unit := do
  let part (x y : Float) : Vec2 := p + Vec2.turned ⟨x, y⟩ spin
  match t with
  | .pebble =>
    circle p 8 (tint stone)
    circle (p + ⟨-2, -3⟩) 3 (tint stoneLight)
  | .branch =>
    segment (part (-12) 5) (part 12 (-4)) 5 (tint wood)
    segment (part 1 0) (part 5 (-10)) 4 (tint wood)
    circle (part 7 (-11)) 4 (tint leaf)
  | .rock =>
    polygon 7 p 19 (tint stone) (0.3 + spin)
    polygon 6 (part (-3) (-4)) 11 (tint stoneLight) (0.1 + spin)
  | .barrel =>
    box p ⟨28, 33⟩ (tint crimson) 8
    box (p + ⟨0, -8⟩) ⟨30, 4⟩ (tint (ink.fade 0.6)) 2
    box (p + ⟨0, 8⟩) ⟨30, 4⟩ (tint (ink.fade 0.6)) 2
    circle p 5 (tint sun)
  | .tree =>
    box (p + ⟨0, 6⟩) ⟨15, 26⟩ (tint bark) 5
    circle (p + ⟨-14, -15⟩) 18 (tint leafShade)
    circle (p + ⟨14, -15⟩) 18 (tint leafShade)
    circle (p + ⟨0, -30⟩) 22 (tint leaf)
    circle (p + ⟨-6, -36⟩) 8 (tint leafLight)
  | .boulder =>
    polygon 8 p 27 (tint stoneShade) (0.2 + spin)
    polygon 7 (part (-4) (-6)) 18 (tint stone) (0.5 + spin)
    segment (part 6 2) (part 14 14) 3 (tint (ink.fade 0.5))
  | .hut =>
    box (p + ⟨0, 10⟩) ⟨62, 42⟩ (tint straw) 4
    box (p + ⟨0, 18⟩) ⟨15, 26⟩ (tint bark) 3
    polygon 3 (p + ⟨0, -18⟩) 43 (tint crimson) (-1.5708)
  | .wall =>
    box (p + ⟨0, -8⟩) ⟨66, 46⟩ (tint cliffTop) 5
    box (p + ⟨0, 20⟩) ⟨66, 18⟩ (tint cliffSide) 5
    for d in [((⟨-16, -14⟩ : Vec2)), ⟨14, -4⟩] do circle (p + d) 5 (tint (ink.fade 0.15))
  | .tower =>
    box (p + ⟨0, -20⟩) ⟨46, 88⟩ (tint stoneLight) 4
    for d in [(-18 : Float), 0, 18] do box (p + ⟨d, -68⟩) ⟨12, 14⟩ (tint stoneLight) 2
    box (p + ⟨0, -34⟩) ⟨10, 18⟩ (tint ink) 5
    for d in [((⟨-13, -8⟩ : Vec2)), ⟨11, 4⟩, ⟨-9, 14⟩, ⟨13, -50⟩] do box (p + d) ⟨12, 6⟩ (tint stone) 2

def drawKind (p : Vec2) (k : Kind) (f : Face := {}) (spin : Float := 0) : Draw Unit :=
  match k with | .foe s => drawSpecies p s f | .thing t => drawThing p t f.tint spin

def Thing.heart : Thing → Vec2 | .tree => ⟨0, -22⟩ | .tower => ⟨0, -20⟩ | _ => .zero


def Thing.tumbles (t : Thing) : Bool := t matches .branch | .rock | .boulder

def Health.cracks (h : Health) : Nat := if h.now = h.max then 0 else if h.share > 0.7 then 1 else if h.share > 0.4 then 2 else 3

def drawCracks (p : Vec2) (t : Thing) (h : Health) (spin : Float := 0) : Draw Unit := do
  let r := t.radius
  let thick := max 1.5 (r * 0.11)
  for i in [0:h.cracks] do
    let along (far bend : Float) : Vec2 := p + t.heart + Vec2.polar (r * far) (i.fastFloat * 2.2 + 0.7 + bend + spin)
    let bends := [along 0.1 0, along 0.4 0.45, along 0.65 (-0.1), along 0.95 0.2]
    for (a, b) in bends.zip (bends.drop 1) do segment a b thick (ink.fade 0.8)

def drawWorn (p : Vec2) (t : Thing) (h : Health) (tint : Color → Color := id) (spin : Float := 0) : Draw Unit := do
  drawThing p t tint spin
  drawCracks p t h (if t.tumbles then spin else 0)

def Route.spin : Route → Float | .straight | .bounces => 0 | .rolls => 0.22 | .returns => 0.5 | .circles => 0.3

def Region.color : Region → Color
  | .field => grassland
  | .forest => woodland
  | .village => villageGround
  | .waste => wasteland
  | .nest => nestGround

def Tile.draw (terrain : @& Terrain) (s : Spot) : Tile → Draw Unit
  | .grass => do
    unless s.region matches .field do box p whole s.region.color
    if n % 5 = 0 then
      for d in [(-5 : Float), 0, 5] do segment (p + ⟨d, 4⟩) (p + ⟨d * 1.6, -4⟩) 2 (leafShade.fade 0.4)
    if n % 23 = 0 && s.region matches .field | .forest | .village then
      circle (p + ⟨13, 9⟩) 4 paper
      circle (p + ⟨13, 9⟩) 1.8 sun
  | .dug => do
    unless s.region matches .field do box p whole s.region.color
    box p ⟨tile * 0.94, tile * 0.94⟩ (cliffSide.fade 0.45) 9
    for (d, r) in [((⟨-11, 6⟩ : Vec2), (4 : Float)), (⟨9, -9⟩, 3), (⟨13, 12⟩, 5)] do circle (p + d) r (cliffTop.fade 0.8)
  | .cliff => do
    box p whole cliffTop
    if (s.beside 0 1).any fun below => !terrain.tiles[below].isCliff then
      rect (p + ⟨-tile / 2, tile / 2 - 14⟩) ⟨tile + 1, 15⟩ cliffSide
    else if n % 3 = 0 then circle (p + ⟨(n % 5).fastFloat * 5 - 10, (n % 4).fastFloat * 6 - 9⟩) 5 (ink.fade 0.12)
where
  p : Vec2 := land.tiles.center s
  tile : Float := land.tiles.tileSize
  whole : Vec2 := ⟨tile + 1, tile + 1⟩
  n : Nat := s.x.val * 7 + s.y.val * 13

def lifted (age : Fin steps) (height : Float) : Vec2 := let t := age.val.fastFloat / steps.fastFloat; ⟨0, -height * 4 * t * (1 - t)⟩
def burstOut : Change := .grow 0.35 1.15 ++ .fade 0.9 0
def ringOut : Change := .grow 0.2 1 ++ .fade 0.8 0
def popUp : Change := .slide .zero ⟨0, -34⟩ ++ .fade 1.6 0
def spinAway : Change := .slide .zero ⟨0, -60⟩ ++ .grow 1 0.4 ++ .fade 1 0

def drawShare (h : Health) (p : Vec2) (width : Float) : Draw Unit := do
  rect (p + ⟨-width / 2, 0⟩) ⟨width, 6⟩ (ink.fade 0.5) 3
  rect (p + ⟨-width / 2, 0⟩) ⟨max 6 (width * h.share), 6⟩ (if h.weak then sun else berry) 3

def shareOf (h : Health) (p : Vec2) (width : Float) : Draw Unit := if h.now ≠ h.max then drawShare h p width else pure ()

def alarmed (clock : Nat) (c : Color) : Color := if clock / 6 % 2 = 0 then omen else c

def Species.hop (s : Species) (clock seed : Nat) : Float :=
  (clock.fastFloat * (match s with | .slime => 0.16 | .goblin => 0.3 | _ => 0.14) + seed.fastFloat).sin.abs
def Species.hopHeight : Species → Float | .slime => 7 | .goblin => 4 | _ => 2
def Species.squash : Species → Float | .slime => 0.24 | .goblin => 0.1 | _ => 0.04

def drawIntent (p : Body.Prowling names) : Draw Unit :=
  match p.mind with
  | .windup w =>
    let k := 1 - w.left.val.fastFloat / 44
    match w.blow with
    | .dash => segment p.pos (p.pos + w.aim * (165 * k)) (p.species.radius * 1.6) (omen.fade 0.35)
    | .stomp => circle p.pos (p.species.stompReach * k) (omen.fade 0.35)
    | .breath => for i in [0:5] do segment p.pos (p.pos + Vec2.polar (245 * k) (w.aim.angle + (i.fastFloat - 2) * 0.17)) 10 (ember.fade 0.3)
  | _ => pure ()

def drawFire (p : Body.Prowling names) (clock : Nat) : Draw Unit :=
  match p.mind with
  | .attack a => if a.blow = .breath then
      for i in [0:16] do
        let t := ((i * 5 + clock * 3) % 80).fastFloat / 80
        let spread := ((i * 37 % 11).fastFloat / 5 - 1) * 0.33
        circle (p.pos + Vec2.polar (p.species.radius + 225 * t) (a.aim.angle + spread)) (8 + 20 * t) ((if i % 2 = 0 then ember else sun).fade (0.85 - 0.7 * t))
    else pure ()
  | _ => pure ()

def drawProwler (p : Body.Prowling names) (name clock : Nat) (hero : Vec2) (lit : Bool) : Draw Unit := do
  shadow p.pos p.species.radius
  let dizzy := p.mind matches .dazed _
  let toward := match p.mind with
    | .idle _ => ⟨0, 0.6⟩
    | .windup w => w.aim
    | .attack a => a.aim
    | _ => (hero - p.pos).unit
  let tremble : Vec2 := if p.mind matches .windup _ then ⟨2 * (clock.fastFloat * 1.6).sin, 0⟩ else .zero
  let hop := if dizzy then 0 else p.species.hop clock name
  let at_ := p.pos + tremble + ⟨0, -p.species.hopHeight * hop⟩
  drawSpecies at_ p.species { toward, dizzy, stretch := if dizzy then 1 else 1 + p.species.squash * (hop - 0.5), flash := if lit then some paper else none }
  if dizzy then for i in [0:3] do polygon 5 (at_ + ⟨0, -p.species.radius - 9⟩ + Vec2.polar 13 (clock.fastFloat * 0.12 + i.fastFloat * 2.094)) 5 sun
  shareOf p.health (p.pos + ⟨0, -p.species.radius - 16⟩) (max 30 (p.species.radius * 1.8))

def liftHeight (kind : Kind) (hero : Hero) : Float := hero.level.radius + kind.radius * 0.9 + 6

def drawHeld (h : Body.Held names) (hero : Hero) (clock : Nat) (ceiling : Float) (last : Bool) (aside : Float) : Draw Unit := do
  let kind := h.cargo.kind
  let wriggle : Vec2 := match h.cargo with
    | .foe _ left => ⟨(if left.val < 60 then 5 else 2.5) * (clock.fastFloat * (if left.val < 60 then 1.3 else 0.6)).sin, 0⟩
    | .thing _ => ⟨0, (clock.fastFloat * 0.2).sin⟩
  let p := hero.pos + ⟨aside, -liftHeight kind hero⟩ + wriggle
  match h.cargo with
  | .foe species left =>
    drawSpecies p species { toward := ⟨0, -0.4⟩, dizzy := true }
    let most := species.patience + 60 * (h.load.grip.val - h.load.weight)
    let width := 44
    rect (p + ⟨-width / 2, -kind.radius - 16⟩) ⟨width, 6⟩ (ink.fade 0.5) 3
    rect (p + ⟨-width / 2, -kind.radius - 16⟩) ⟨max 6 (width * left.val.fastFloat / most.fastFloat), 6⟩ sky 3
  | .thing thing =>
    drawWorn p thing h.health (if last then alarmed clock else id)
    drawShare h.health ⟨p.x, max (ceiling + 4) (p.y - kind.tall - 16)⟩ (min 44 (kind.radius * 2))

def drawFlying (f : Body.Flying names) (clock : Nat) : Draw Unit := do
  let arc := match f.flight with
    | .kicked => 8
    | .thrown => match f.route with
      | .straight => min 26 (f.left.val.fastFloat * 1.3)
      | .rolls => min 26 ((f.left.val - Route.rolls.extraTime).fastFloat * 1.3)
      | .returns => 20
      | .circles => 14
      | .bounces => 6 + 20 * (f.left.val.fastFloat * 0.3).sin.abs
    | .blown => 34 * (f.left.val.fastFloat * 0.224).sin.abs
  shadow f.pos (f.kind.radius * 0.9) 0.18
  for i in [1:4] do circle (f.pos + ⟨0, -arc⟩ - f.speed * (i.fastFloat * 1.6)) (f.kind.radius * (0.8 - 0.17 * i.fastFloat)) (paper.fade (0.4 - 0.1 * i.fastFloat))
  let p := f.pos + ⟨0, -arc + 2 * (clock.fastFloat * 0.8).sin⟩
  match f.kind with
  | .foe s => drawSpecies p s { toward := f.speed.unit, dizzy := true }
  | .thing t =>
    drawWorn p t f.health id (clock.fastFloat * f.route.spin)
    shareOf f.health (p + ⟨0, -t.tall - 16⟩) 34

def drawHero (h : Hero) (clock : Nat) (carrying : Bool) (walking : Bool) (swing growing : Float) : Draw Unit := do
  let r := h.level.radius * (1 + 0.35 * growing * (clock.fastFloat * 0.7).sin.abs)
  shadow h.pos r
  let blink := h.guard.any fun g => g.val / 4 % 2 == 1
  let hop : Vec2 := if walking then ⟨0, -3 * (clock.fastFloat * 0.35).sin.abs⟩ else .zero
  let p := h.pos + hop
  let skin := if blink then paper else amber
  let across : Vec2 := ⟨-h.facing.y, h.facing.x⟩
  let step := if walking then (clock.fastFloat * 0.35).sin * 4 else 0
  for side in [(-1 : Float), 1] do
    let foot := p + ⟨side * r * 0.45, r * 0.85 + side * step * 0.5⟩
    box foot ⟨r * 0.6, r * 0.42⟩ skin 4
    box foot ⟨r * 0.6, r * 0.42⟩ (ink.fade 0.4) 4
  for side in [(-1 : Float), 1] do
    let hand := if carrying then p + ⟨side * r * 0.95, -r * 0.85⟩ else p + across * (side * r * 1.05) + h.facing * (r * (0.25 + 1.1 * swing))
    segment (p + ⟨side * r * 0.6, 0⟩) hand (r * 0.42) skin
    segment (p + ⟨side * r * 0.6, 0⟩) hand (r * 0.42) (ink.fade 0.12)
    circle hand (r * 0.36) skin
  circle p r skin
  box (p + ⟨0, r * 0.62⟩) ⟨r * 1.5, r * 0.5⟩ berry (r * 0.25)
  box (p + ⟨0, -r * 0.62⟩) ⟨r * 1.35, r * 0.28⟩ berry (r * 0.12)
  drawEyes (p + ⟨0, -r * 0.12⟩) (r * 0.36) (r * 0.22) { toward := h.facing }
  circle (p + ⟨-r * 0.55, r * 0.2⟩) (r * 0.13) (berry.fade 0.45)
  circle (p + ⟨r * 0.55, r * 0.2⟩) (r * 0.13) (berry.fade 0.45)

def freshest (t : Trail steps α) : Float := Id.run do
  let mut out := 0
  for (_, age) in t do out := max out (1 - age.val.fastFloat / steps.fastFloat)
  return out

def lobes (g : Grain) (draw : Vec2 → Float → Draw Unit) : Draw Unit := do
  for i in [0:3] do draw (g.pos + Vec2.polar (g.size * 0.5) (g.angle + i.fastFloat * 2.0944)) (g.size * (0.7 - 0.08 * i.fastFloat))

def puffRim (g : Grain) : Draw Unit := lobes g fun p r => circle p (r + 2) stoneShade
def puffShade (g : Grain) : Draw Unit := lobes g fun p r => circle p r stoneLight
def puffLight (g : Grain) : Draw Unit := lobes g fun p r => circle (p + ⟨r * -0.08, r * -0.22⟩) (r * 0.84) paper

def billow (puffs : (Grain → Draw Unit) → Draw Unit) : Draw Unit := do
  puffs puffRim
  puffs puffShade
  puffs puffLight

def smokeOf (f : Footfall) (look : Grain → Draw Unit) : Spray 34 :=
  let r := f.size
  { origin := f.foot, count := 1, size := ⟨r * 0.5, r * 0.75⟩, reach := ⟨r * 0.6, r * 1.3⟩, heading := .toward (.zero - f.way) 0.6, turn := ⟨-0.04, 0.04⟩, shortest := 26
    change := .slide .zero ⟨0, -r * 0.5⟩ ++ .grow 1 0, ease := .speedUp, look }

def dustAt (l : Landing) (look : Grain → Draw Unit) : Spray 22 :=
  { origin := l.pos, count := 6 + (l.size / 8).toUInt32.toNat, size := ⟨7, 7 + l.size * 0.25⟩, reach := ⟨l.size * 0.9 + 8, l.size * 1.2 + 20⟩, apart := 6, shortest := 16, change := .slide .zero ⟨0, -6⟩ ++ .grow 1 0, ease := .speedUp, look }

def Thing.shardColors : Thing → Color × Array Color
  | .pebble | .rock | .boulder => (stone, #[stoneLight, stoneShade])
  | .tower => (stoneLight, #[stone, stoneShade])
  | .branch => (wood, #[bark, leaf])
  | .tree => (leaf, #[leafLight, leafShade, bark, wood])
  | .barrel => (crimson, #[wood, ink])
  | .hut => (straw, #[crimson, bark])
  | .wall => (cliffTop, #[cliffSide, stone])

def vanishLate : Change := .fade 3 0 ++ .grow 1.2 0.5

def shardsOf (t : Thing) (p : Vec2) : Spray 26 :=
  let r := t.radius
  let (color, others) := t.shardColors
  { origin := p, count := 14, size := ⟨r * 0.25, r * 0.6⟩, reach := ⟨r * 0.8 + 10, r * 2.2 + 40⟩, flight := .tossed ⟨16, r + 46⟩ 18, apart := r * 0.5, turn := ⟨-0.4, 0.4⟩, shortest := 18
    change := vanishLate, look := fun g => box g.pos ⟨g.size, g.size * 0.7⟩ (g.among color others) 2 g.angle }

def splashOf (s : Species) (p : Vec2) : Spray 26 :=
  let r := s.radius
  { origin := p, count := 12, size := ⟨r * 0.2, r * 0.48⟩, reach := ⟨r + 12, r * 2.4 + 34⟩, flight := .tossed ⟨12, r + 40⟩ 20, apart := r * 0.4, shortest := 16
    change := vanishLate, look := fun g => circle g.pos g.size s.color }

def starsOf (r : Float) (p : Vec2) : Spray 26 :=
  { origin := p, count := 5, size := ⟨5, 9⟩, reach := ⟨r + 24, r * 2 + 60⟩, turn := ⟨-0.3, 0.3⟩, shortest := 14
    change := .grow 1.2 0.2 ++ .fade 2 0, look := fun g => polygon 5 g.pos g.size (g.among sun #[paper]) g.angle }

def Wreck.pieces (w : Wreck) : List (Spray 26) :=
  match w.kind with
  | .foe s => [splashOf s w.pos, starsOf s.radius w.pos]
  | .thing t => [shardsOf t w.pos, starsOf t.radius w.pos]

def drawWreck (w : Wreck) (age : Fin steps) : Draw Unit := do
  posed (burstOut.during age .slowDown) w.pos do circle w.pos (w.kind.radius * 1.9) paper 5
  match w.kind with
  | .foe s => posed (spinAway.during age .slowDown) w.pos do drawSpecies w.pos s { dizzy := true }
  | .thing .barrel => pure ()
  | .thing _ => posed (popUp.during age .slowDown) w.pos do
      box (w.pos + ⟨0, -34⟩) ⟨92, 28⟩ (ink.fade 0.75) 14
      text "壊れた！" (w.pos + ⟨0, -34⟩) 18 paper

def quakeOf (fx : Effects) (clock : Nat) : Vec2 := Id.run do
  let mut size := 0
  for (s, age) in fx.quake do size := max size (s * (1 - age.val.fastFloat / 16))
  let t := clock.fastFloat
  return Vec2.mk (t * 2.3).sin (t * 3.1).cos * (size * shake.val)

def Body.heaviness : Body names → Option (Vec2 × Nat)
  | .prowling p => some (p.pos, p.species.heft p.health)
  | .lying l => some (l.pos, l.thing.weight)
  | _ => none

def Body.hides (body : Body names) (h : Hero) : Bool :=
  let covers (pos : Vec2) (radius : Float) := pos.y > h.pos.y && Vec2.dist pos h.pos < radius + h.level.radius
  match body with
  | .prowling p => covers p.pos p.species.radius
  | .lying l => covers l.pos (l.thing.radius * 1.6)
  | _ => false

structure Layer where
  depth : Float
  look : Draw Unit

def Body.layer (b : Battle) (eye : Camera) (flash : Crowd names (Option (Fin 7))) (stuck : Crowd names (Option (Fin 34))) (r : Ref names) : Body names → Option Layer
  | .prowling p => if eye.sees p.pos 90 then some { depth := p.pos.y, look := drawProwler p r.name b.clock b.hero.pos (flash.get r).isSome } else none
  | .lying l => if eye.sees l.pos 100 then
      let shaking : Vec2 := match stuck.get r with
        | some age => ⟨4 * (age.val.fastFloat * 1.5).sin * (1 - age.val.fastFloat / 34), 0⟩
        | none => .zero
      some { depth := l.pos.y, look := do shadow l.pos l.thing.radius; drawWorn (l.pos + shaking) l.thing l.health; shareOf l.health (l.pos + ⟨0, -l.thing.tall - 16⟩) 34 } else none
  | .flying f => if eye.sees f.pos 90 then some { depth := f.pos.y + 1, look := drawFlying f b.clock } else none
  | .held _ | .broken _ => none

def Battle.shaken (b : Battle) (fx : Effects) : Camera := { b.camera with focus := b.camera.focus + quakeOf fx b.clock }

def edged (p : Vec2) (r : Float) (outline : Float := 0) : Draw Unit := do
  circle p (r + 1.5) (ink.fade 0.8) (if outline > 0 then outline + 3 else 0)
  circle p r paper outline

def drawCourse (c : Course) : Draw Unit := do
  for (p, k) in c.path.zipIdx do
    if k % 2 = 1 && Vec2.dist p c.goal > c.radius + 6 then edged p 3
  edged c.goal c.radius 3

def Course.wastes (c : Course) (kind : Kind) : Bool := c.breaks && kind matches .thing _ && kind ≠ .thing .barrel

/-- 技の札 -/
structure Tag where
  words : String
  size : Float
  color : Color

def Tag.width (t : Tag) : Float := t.size * (t.words.length.fastFloat + 1.2)

def drawTags (tags : List Tag) : Draw Unit := do
  let mut left : Float := 8
  for tag in tags do
    let p : Vec2 := ⟨left + tag.width / 2, 519⟩
    box p ⟨tag.width, tag.size + 11⟩ (ink.fade 0.7) (tag.size / 2 + 5)
    text tag.words p tag.size tag.color
    left := left + tag.width + 6

def Hands.wasted (hands : Hands names) (courses : Array Course) : Bool × Bool :=
  let wastes (k : Nat) (g : Grasp names) : Bool := courses[k]?.any (·.wastes g.kind)
  match hands with
  | .empty => (false, false)
  | .one g => (wastes 0 g, false)
  | .two a b => (wastes 0 a, wastes 1 b)

def Hands.tags (hands : Hands names) (courses : Array Course) : List Tag :=
  let (first, second) := hands.wasted courses
  let warning : List Tag := if first || second then [{ words := "投げると壊れる", size := 14, color := paper }] else []
  match hands with
  | .empty | .one _ => warning
  | .two a b => { words := (Combo.of a.kind b.kind 0).called, size := 18, color := sun } :: warning

def drawHands (hands : Hands names) (hero : Hero) (clock : Nat) (courses : Array Course) (ceiling : Float) : Draw Unit := do
  let (first, second) := hands.wasted courses
  match hands with
  | .empty => pure ()
  | .one g => drawHeld g.held hero clock ceiling first 0
  | .two a b =>
    drawHeld a.held hero clock ceiling first (-a.kind.radius - 3)
    drawHeld b.held hero clock ceiling second (b.kind.radius + 3)

def drawAim (b : Battle) (fx : Effects) (courses : Array Course) : Draw Unit := do
  through (b.shaken fx) do for course in courses do drawCourse course
  drawTags ((Hands.within b.bodies).tags courses)
  if let some place := b.aiming.mouse then
    edged place.vec 12 3
    edged place.vec 2.5

def drawUprootable (terrain : @& Terrain) (w : Wall) (strength : Float) : Draw Unit := do
  for s in w.heart :: w.beside do box (terrain.tiles.center s) ⟨36, 36⟩ (paper.fade strength) 8

def drawBattle (b : Battle) (fx : Effects) (courses : Array Course := #[]) : Draw Unit := do
  let eye := b.shaken fx
  through eye do
    b.terrain.tiles.draw eye.shown fun s tile => tile.draw b.terrain s
    billow fun look => fx.smoke.spray fun f => [smokeOf f look]
    billow fun look => fx.dust.spray fun l => [dustAt l look]
    for body in b.bodies do if let .prowling p := body then drawIntent p
    let hands := Hands.within b.bodies
    unless hands matches .two .. do
      let ground := b.ground
      if hands matches .empty then for s in ground.graspable b.hero do circle s.pos (s.radius + 7) (paper.fade 0.35) 2
      match ground.choose b.hero .button none with
      | some (.body s) => if s.weight ≤ b.hero.level.val then circle s.pos (s.radius + 7) (paper.fade 0.75) 3
      | some (.wall u) => drawUprootable b.terrain u.wall (if b.aiming.mouse.isSome then 0.25 else 0.5)
      | none => pure ()
      if let some (.wall u) := (b.aiming.mouse.map eye.toWorld).bind fun place => ground.choose b.hero .mouse (some place) then drawUprootable b.terrain u.wall 0.6
    let flash := fx.flash.lit b.names
    let stuck := fx.stuck.lit b.names
    let hero : Array Layer := #[{ depth := b.hero.pos.y, look := do
      drawHero b.hero b.clock (!(hands matches .empty)) fx.walking (freshest fx.swing) (freshest fx.growth)
      drawHands hands b.hero b.clock courses (eye.toWorld ⟨0, 0⟩).y }]
    let layers := hero ++ b.bodies.foldRef #[] fun all r body => match body.layer b eye flash stuck r with | some l => all.push l | none => all
    for l in layers.qsort (fun x y => x.depth < y.depth) do l.look
    if b.bodies.any (·.hides b.hero) then
      circle b.hero.pos (b.hero.level.radius + 8) ink 7
      circle b.hero.pos (b.hero.level.radius + 7) amber 4
    for body in b.bodies do if let .prowling p := body then drawFire p b.clock
    let budged := b.bodies.foldRef #[] fun all r body => match stuck.get r, body.heaviness with
      | some age, some (pos, weight) => all.push (age, pos, weight)
      | _, _ => all
    for (age, pos, weight) in budged do posed (popUp.during age .slowDown) pos do
      box (pos + ⟨0, -48⟩) ⟨78, 28⟩ (paper.fade 0.9) 14
      text s!"重さ {weight}" (pos + ⟨0, -48⟩) 19 ink
    fx.wrecks.spray fun w => if eye.sees w.pos 160 then w.pieces else []
    for (w, age) in fx.wrecks do drawWreck w age
    for (s, age) in fx.rings do posed (ringOut.during age .slowDown) s.pos do circle s.pos s.reach paper 8
    for (s, age) in fx.blasts do
      posed (burstOut.during age .slowDown) s.pos do
        circle s.pos s.reach ember
        circle s.pos (s.reach * 0.6) sun
    for (h, age) in fx.pops do posed (popUp.during age .slowDown) h.pos do
      let size := 17 + 3 * h.power.fastFloat.log2
      circle (h.pos + ⟨0, -26⟩) (size * 0.85) (ink.fade 0.6)
      text (toString h.power) (h.pos + ⟨0, -26⟩) size sun

def drawGauge (p : Vec2) (width share : Float) (c : Color) : Draw Unit := do
  rect p ⟨width, 16⟩ (ink.fade 0.55) 8
  if share > 0 then rect (p + ⟨2, 2⟩) ⟨max 12 ((width - 4) * min 1 share), 12⟩ c 6

def Verdict.healthLeft (v : Verdict) (h : Health) : Nat := match v with | .won => h.now.val | .lost => 0

def drawPlaque (p size : Vec2) : Draw Unit := box p size (ink.fade 0.6) 12

def drawSpree (spree : Spree) (cheer : Float) : Draw Unit := do
  let size := min 74 (34 + 5 * spree.count.fastFloat.log2) * (1 + 0.18 * cheer)
  let shown := min 1 (spree.left.val.fastFloat / 25)
  let center : Vec2 := ⟨850, 128⟩
  for shift in ([⟨-2, 0⟩, ⟨2, 0⟩, ⟨0, -2⟩, ⟨0, 3⟩] : List Vec2) do
    text (toString spree.count) (center + shift) size (ink.fade shown)
    text "連続撃破！" (center + ⟨0, 48⟩ + shift) 20 (ink.fade shown)
  text (toString spree.count) center size ((if spree.count ≥ 50 then ember else sun).fade shown)
  text "連続撃破！" (center + ⟨0, 48⟩) 20 (paper.fade shown)

def drawHud (b : Battle) (fx : Effects) (health : Nat) : Draw Unit := do
  let h := b.hero
  circle ⟨46, 44⟩ 30 (ink.fade 0.6)
  text (toString h.level.val) ⟨46, 44⟩ 34 sun
  drawGauge ⟨84, 24⟩ 210 (health.fastFloat / h.health.max.val.fastFloat) berry
  drawGauge ⟨84, 46⟩ 210 (if h.level.next?.isSome then h.xp.fastFloat / h.level.toNext.fastFloat else 1) sky
  text s!"{health}/{h.health.max.val}" ⟨189, 32⟩ 12 paper
  drawPlaque ⟨908, 32⟩ ⟨80, 32⟩
  text (clockText b.clock) ⟨908, 32⟩ 22 paper
  drawPlaque ⟨876, 70⟩ ⟨144, 34⟩
  text s!"{b.felled} 体撃破" ⟨876, 70⟩ 20 sun
  if let some spree := fx.spree then
    if spree.count ≥ 5 then drawSpree spree (freshest fx.cheer)
  for body in b.bodies do
    if let .prowling p := body then
      if p.species = .dragon && Vec2.dist p.pos h.pos < 700 then
        drawGauge ⟨280, 500⟩ 400 p.health.share (if p.health.weak then sun else berry)
        drawPlaque ⟨480, 480⟩ ⟨220, 28⟩
        text (if p.health.weak then "弱っている！ 掴め！" else "ドラゴン") ⟨480, 480⟩ 18 paper
  for (level, age) in fx.growth do
    posed ((Change.grow 0.6 1.2 ++ .fade 3 0).during age .slowDown) ⟨480, 150⟩ do
      drawPlaque ⟨480, 158⟩ ⟨340, 104⟩
      text s!"レベル {level.val}！" ⟨480, 140⟩ 46 sun
      text (if Thing.wall.weight ≤ level.val then s!"重さ {level.val} と、壁も掴める" else s!"重さ {level.val} まで掴める") ⟨480, 184⟩ 22 paper

def titleCast : List (Kind × Vec2) := [
  (.foe .slime, ⟨250, 66⟩), (.thing .rock, ⟨390, 62⟩), (.foe .goblin, ⟨560, 62⟩), (.thing .barrel, ⟨710, 62⟩),
  (.thing .tower, ⟨90, 250⟩), (.foe .orc, ⟨92, 400⟩), (.thing .tree, ⟨96, 110⟩),
  (.foe .dragon, ⟨862, 230⟩), (.foe .golem, ⟨866, 400⟩), (.thing .pebble, ⟨858, 100⟩),
  (.thing .hut, ⟨250, 501⟩), (.thing .branch, ⟨420, 486⟩), (.foe .slime, ⟨560, 484⟩), (.thing .boulder, ⟨710, 482⟩)]

def drawTitle : Draw Unit := do
  for (kind, p) in titleCast do
    shadow p kind.radius
    drawKind p kind {}

def drawWorld (w : World) : Draw Unit := do
  clear grassland
  let best := w.kept.records.of? land.mark
  match w.phase with
  | .title t => through .screen drawTitle; (t.screen best w.kept.theme).draw
  | .playing p =>
    let courses := p.battle.foresee
    drawBattle p.battle w.effects courses; drawAim p.battle w.effects courses; drawHud p.battle w.effects p.battle.hero.health.now.val
  | .settling s => drawBattle s.battle w.effects; drawHud s.battle w.effects (s.verdict.healthLeft s.battle.hero.health)
  | .over o => drawBattle o.battle w.effects; drawHud o.battle w.effects (o.verdict.healthLeft o.battle.hero.health); (o.screen best).draw

@[export game_draw] def look [Tuning] (w : World) : FloatArray := renderIn w.kept.theme (drawWorld w)
end Game
