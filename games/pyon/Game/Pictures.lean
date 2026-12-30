import Game.Field
import Game.Frog
import Game.Palette
namespace Game
open Igata Draw

structure Plain where

structure Pebble where
  at_ : Vec2 := ⟨-8, -6⟩

structure Depth where
  covered : Bool := false

structure Bloom where
  share : Float := 1

structure Ripple where
  shift : Float := 0

structure Facing where
  side : LeftRight := .right

structure HopperFace extends Facing where
  crouch : Float := 0

structure Stance extends Facing where
  size : Vec2 := ⟨31, 24⟩
  legs : Float := 1
  smiling : Bool := true

def wholeTile : Vec2 := ⟨tile + 1, tile + 1⟩

def sketchCloud (p : Vec2) : Sketch Unit := do
  for (d, r) in [((⟨-34, 6⟩ : Vec2), (22 : Float)), (⟨0, -6⟩, 32), (⟨36, 6⟩, 24)] do circle (p + d) r (paper.fade 0.75)

def sketchGrassySoil (p : Vec2) : Sketch Unit := do
  box p wholeTile soil
  box (p + ⟨0, -14⟩) ⟨tile + 1, 14⟩ grass
  for i in [0:3] do circle (p + ⟨-13 + 13 * i.fastFloat, -7⟩) 6.5 grass

def sketchBuriedSoil (f : Pebble) (p : Vec2) : Sketch Unit := do
  box p wholeTile soil
  circle (p + f.at_) 3 bark

def sketchBranch (p : Vec2) : Sketch Unit := do
  box (p + ⟨0, -13⟩) ⟨tile + 2, 13⟩ bark 5
  circle (p + ⟨-8, -20⟩) 5 grass
  circle (p + ⟨10, -5⟩) 5 grass

def sketchThorn (f : Depth) (p : Vec2) : Sketch Unit := do
  for i in [0:3] do polygon 3 (p + ⟨-13 + 13 * i.fastFloat, 11⟩) 12 (if f.covered then deepThorn else thorn) (-1.5708)

def sketchMushroom (p : Vec2) : Sketch Unit := do
  box (p + ⟨0, 8⟩) ⟨18, 26⟩ paper 6
  box (p + ⟨0, -9⟩) ⟨44, 22⟩ mushroom 11
  for d in [(-12 : Float), 1, 13] do circle (p + ⟨d, -11⟩) 3.5 paper

def sketchLift (p : Vec2) : Sketch Unit := do
  box (p + ⟨0, 7⟩) ⟨tile * 2, 14⟩ leaf 7
  segment (p + ⟨-32, 5⟩) (p + ⟨32, 5⟩) 2 (paper.fade 0.6)
  for d in [(-18 : Float), 0, 18] do segment (p + ⟨d, 5⟩) (p + ⟨d + 7, 11⟩) 2 (paper.fade 0.4)

def sketchDrop (p : Vec2) : Sketch Unit := do
  polygon 3 (p + ⟨0, -6⟩) 8 water (-1.5708)
  circle (p + ⟨0, 2⟩) 7.5 water
  circle (p + ⟨-2.5, 1⟩) 2.2 (paper.fade 0.9)

def sketchStem (p : Vec2) : Sketch Unit := do
  segment (p + ⟨0, 20⟩) (p + ⟨0, -14⟩) 4 leaf
  circle (p + ⟨7, 6⟩) 5 leaf

def sketchBud (p : Vec2) : Sketch Unit := do
  sketchStem p
  box (p + ⟨0, -20⟩) ⟨12, 18⟩ bud 6

def sketchFlower (f : Bloom) (p : Vec2) : Sketch Unit := do
  sketchStem p
  for i in [0:6] do circle (p + ⟨0, -20⟩ + Vec2.polar (10 * f.share) (i.fastFloat * 1.0472)) (4 + 4 * f.share) petal
  circle (p + ⟨0, -20⟩) 6 pollen

def sketchPond (f : Ripple) (p : Vec2) : Sketch Unit := do
  box p ⟨100, 18⟩ water 9
  box (p + ⟨f.shift, -3⟩) ⟨56, 4⟩ (paper.fade 0.5) 2
  segment (p + ⟨38, 0⟩) (p + ⟨38, -52⟩) 4 leaf
  box (p + ⟨38, -56⟩) ⟨10, 26⟩ bark 5
  segment (p + ⟨30, 0⟩) (p + ⟨24, -40⟩) 3 leaf
  box (p + ⟨-30, -8⟩) ⟨26, 8⟩ grass 4

def sketchLadybug (f : Facing) (p : Vec2) : Sketch Unit := do
  circle (p + ⟨f.side.sign * 11, 3⟩) 7 ink
  box p ⟨28, 22⟩ ladybug 11
  box (p + ⟨0, 9⟩) ⟨26, 6⟩ ink 3
  segment (p + ⟨0, -10⟩) (p + ⟨0, 6⟩) 2 ink
  circle (p + ⟨-7, -2⟩) 3 ink
  circle (p + ⟨7, -2⟩) 3 ink

def sketchHopper (f : HopperFace) (p : Vec2) : Sketch Unit := do
  let s := f.side.sign
  let knee := -16 + 8 * f.crouch
  segment (p + ⟨-s * 4, 2⟩) (p + ⟨-s * 13, knee⟩) 4 hopperLeg
  segment (p + ⟨-s * 13, knee⟩) (p + ⟨-s * 15, 11⟩) 4 hopperLeg
  box (p + ⟨0, 2⟩) ⟨30, 13⟩ hopper 6
  circle (p + ⟨s * 13, -1⟩) 7 hopper
  circle (p + ⟨s * 15, -3⟩) 2.5 ink

def sketchFrog (f : Stance) (p : Vec2) : Sketch Unit := do
  let s := f.side.sign
  let size := f.size
  let foot := p.y + Frog.half.y
  let body : Vec2 := ⟨p.x, foot - size.y / 2 - f.legs⟩
  for d in [(-9 : Float), 9] do
    segment ⟨p.x + d, body.y + size.y * 0.3⟩ ⟨p.x + d * 1.2, foot - 2⟩ 6 frogShade
    box ⟨p.x + d * 1.2 + s * 3, foot - 2⟩ ⟨13, 5⟩ frogShade 2.5
  box body size frogSkin (min size.x size.y / 2)
  box (body + ⟨s * 3, size.y * 0.18⟩) ⟨size.x * 0.6, size.y * 0.5⟩ belly (size.y * 0.22)
  for d in [(-7 : Float), 8] do
    let eye := body + ⟨s * 3 + d, -size.y / 2 - 1⟩
    circle eye 6.5 frogSkin
    circle eye 4.5 paper
    if f.smiling then circle (eye + ⟨s * 1.5, 0⟩) 2.4 ink else segment (eye + ⟨-2, 0⟩) (eye + ⟨2, 0⟩) 1.6 ink

/-- 登場する絵 -/
pictures where
  /-- カエル -/
  frog (f : Stance) := sketchFrog f
  /-- てんとう虫 -/
  beetle (f : Facing) := sketchLadybug f
  /-- バッタ -/
  grasshopper (f : HopperFace) := sketchHopper f
  /-- しずく -/
  dewdrop (_f : Plain) := sketchDrop
  /-- つぼみ -/
  closedBud (_f : Plain) := sketchBud
  /-- 花 -/
  flower (f : Bloom) := sketchFlower f
  /-- 池 -/
  pond (f : Ripple) := sketchPond f
  /-- 動く葉 -/
  raft (_f : Plain) := sketchLift
  /-- 草の生えた土 -/
  grassySoil (_f : Plain) := sketchGrassySoil
  /-- 土 -/
  buriedSoil (f : Pebble) := sketchBuriedSoil f
  /-- 枝 -/
  twig (_f : Plain) := sketchBranch
  /-- いばら -/
  spikes (f : Depth) := sketchThorn f
  /-- はねるきのこ -/
  toadstool (_f : Plain) := sketchMushroom
  /-- 雲 -/
  cloud (_f : Plain) := sketchCloud
end Game
