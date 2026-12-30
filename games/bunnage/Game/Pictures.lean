import Game.Kind
import Game.Traits
import Game.Palette
namespace Game
open Igata Draw

structure Face where
  toward : Vec2 := ⟨0.5, 0.5⟩
  dizzy : Bool := false
  stretch : Float := 1
  flash : Option Color := none

def Face.tint (f : Face) (c : Color) : Color := f.flash.getD c

structure ThingFace where
  spin : Float := 0
  flash : Option Color := none

def ThingFace.tint (f : ThingFace) (c : Color) : Color := f.flash.getD c

structure HeroFace where
  radius : Float := Level.first.radius
  toward : Vec2 := ⟨0.5, 0.5⟩
  carrying : Bool := false
  step : Float := 0
  swing : Float := 0
  blinks : Bool := false

def drawEyes (p : Vec2) (gap size : Float) (f : Face) : Sketch Unit := do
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

def sketchSpecies (s : Species) (f : Face) (p : Vec2) : Sketch Unit := do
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

def sketchThing (t : Thing) (f : ThingFace) (p : Vec2) : Sketch Unit := do
  let part (x y : Float) : Vec2 := p + Vec2.turned ⟨x, y⟩ f.spin
  match t with
  | .pebble =>
    circle p 8 (f.tint stone)
    circle (p + ⟨-2, -3⟩) 3 (f.tint stoneLight)
  | .branch =>
    segment (part (-12) 5) (part 12 (-4)) 5 (f.tint wood)
    segment (part 1 0) (part 5 (-10)) 4 (f.tint wood)
    circle (part 7 (-11)) 4 (f.tint leaf)
  | .rock =>
    polygon 7 p 19 (f.tint stone) (0.3 + f.spin)
    polygon 6 (part (-3) (-4)) 11 (f.tint stoneLight) (0.1 + f.spin)
  | .barrel =>
    box p ⟨28, 33⟩ (f.tint crimson) 8
    box (p + ⟨0, -8⟩) ⟨30, 4⟩ (f.tint (ink.fade 0.6)) 2
    box (p + ⟨0, 8⟩) ⟨30, 4⟩ (f.tint (ink.fade 0.6)) 2
    circle p 5 (f.tint sun)
  | .tree =>
    box (p + ⟨0, 6⟩) ⟨15, 26⟩ (f.tint bark) 5
    circle (p + ⟨-14, -15⟩) 18 (f.tint leafShade)
    circle (p + ⟨14, -15⟩) 18 (f.tint leafShade)
    circle (p + ⟨0, -30⟩) 22 (f.tint leaf)
    circle (p + ⟨-6, -36⟩) 8 (f.tint leafLight)
  | .boulder =>
    polygon 8 p 27 (f.tint stoneShade) (0.2 + f.spin)
    polygon 7 (part (-4) (-6)) 18 (f.tint stone) (0.5 + f.spin)
    segment (part 6 2) (part 14 14) 3 (f.tint (ink.fade 0.5))
  | .hut =>
    box (p + ⟨0, 10⟩) ⟨62, 42⟩ (f.tint straw) 4
    box (p + ⟨0, 18⟩) ⟨15, 26⟩ (f.tint bark) 3
    polygon 3 (p + ⟨0, -18⟩) 43 (f.tint crimson) (-1.5708)
  | .wall =>
    box (p + ⟨0, -8⟩) ⟨66, 46⟩ (f.tint cliffTop) 5
    box (p + ⟨0, 20⟩) ⟨66, 18⟩ (f.tint cliffSide) 5
    for d in [((⟨-16, -14⟩ : Vec2)), ⟨14, -4⟩] do circle (p + d) 5 (f.tint (ink.fade 0.15))
  | .tower =>
    box (p + ⟨0, -20⟩) ⟨46, 88⟩ (f.tint stoneLight) 4
    for d in [(-18 : Float), 0, 18] do box (p + ⟨d, -68⟩) ⟨12, 14⟩ (f.tint stoneLight) 2
    box (p + ⟨0, -34⟩) ⟨10, 18⟩ (f.tint ink) 5
    for d in [((⟨-13, -8⟩ : Vec2)), ⟨11, 4⟩, ⟨-9, 14⟩, ⟨13, -50⟩] do box (p + d) ⟨12, 6⟩ (f.tint stone) 2

def sketchHero (f : HeroFace) (p : Vec2) : Sketch Unit := do
  let r := f.radius
  let skin := if f.blinks then paper else amber
  let across : Vec2 := ⟨-f.toward.y, f.toward.x⟩
  for side in [(-1 : Float), 1] do
    let foot := p + ⟨side * r * 0.45, r * 0.85 + side * f.step * 0.5⟩
    box foot ⟨r * 0.6, r * 0.42⟩ skin 4
    box foot ⟨r * 0.6, r * 0.42⟩ (ink.fade 0.4) 4
  for side in [(-1 : Float), 1] do
    let hand := if f.carrying then p + ⟨side * r * 0.95, -r * 0.85⟩ else p + across * (side * r * 1.05) + f.toward * (r * (0.25 + 1.1 * f.swing))
    segment (p + ⟨side * r * 0.6, 0⟩) hand (r * 0.42) skin
    segment (p + ⟨side * r * 0.6, 0⟩) hand (r * 0.42) (ink.fade 0.12)
    circle hand (r * 0.36) skin
  circle p r skin
  box (p + ⟨0, r * 0.62⟩) ⟨r * 1.5, r * 0.5⟩ berry (r * 0.25)
  box (p + ⟨0, -r * 0.62⟩) ⟨r * 1.35, r * 0.28⟩ berry (r * 0.12)
  drawEyes (p + ⟨0, -r * 0.12⟩) (r * 0.36) (r * 0.22) { toward := f.toward }
  circle (p + ⟨-r * 0.55, r * 0.2⟩) (r * 0.13) (berry.fade 0.45)
  circle (p + ⟨r * 0.55, r * 0.2⟩) (r * 0.13) (berry.fade 0.45)

/-- 登場する絵 -/
pictures where
  /-- 主人公 -/
  hero (f : HeroFace) := sketchHero f
  /-- スライム -/
  slime (f : Face) := sketchSpecies .slime f
  /-- ゴブリン -/
  goblin (f : Face) := sketchSpecies .goblin f
  /-- オーク -/
  orc (f : Face) := sketchSpecies .orc f
  /-- ゴーレム -/
  golem (f : Face) := sketchSpecies .golem f
  /-- ドラゴン -/
  dragon (f : Face) := sketchSpecies .dragon f
  /-- 小石 -/
  pebble (f : ThingFace) := sketchThing .pebble f
  /-- 枝 -/
  branch (f : ThingFace) := sketchThing .branch f
  /-- 岩 -/
  rock (f : ThingFace) := sketchThing .rock f
  /-- 樽 -/
  barrel (f : ThingFace) := sketchThing .barrel f
  /-- 木 -/
  tree (f : ThingFace) := sketchThing .tree f
  /-- 大岩 -/
  boulder (f : ThingFace) := sketchThing .boulder f
  /-- 小屋 -/
  hut (f : ThingFace) := sketchThing .hut f
  /-- 壁 -/
  wall (f : ThingFace) := sketchThing .wall f
  /-- 塔 -/
  tower (f : ThingFace) := sketchThing .tower f
end Game
