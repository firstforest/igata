import Game.Canvas
import Game.Palette
namespace Game
open Igata Draw

def Side.color : Side → Color | .mine => mineInk | .theirs => theirsInk
def Side.deep : Side → Color | .mine => mineDeep | .theirs => theirsDeep
def Side.shine : Side → Color | .mine => mineShine | .theirs => theirsShine

structure Bearing where
  toward : Vec2 := ⟨1, 0⟩
  kicked : Bool := false
  smeared : Bool := false
  tank : Float := 1

structure Swim where
  toward : Vec2 := ⟨1, 0⟩

structure Plain where

def kickback (kicked : Bool) : Float := if kicked then 2.5 else 0

def sketchPainter (side : Side) (f : Bearing) (p : Vec2) : Sketch Unit := do
  let body := p - f.toward * kickback f.kicked
  circle (p + ⟨0, 5⟩) 15 (ink.fade 0.3)
  segment body (body + f.toward * (22 : Float)) 11 ink
  segment (body + f.toward * (6 : Float)) (body + f.toward * (20 : Float)) 6 paper
  if f.smeared then circle body 19 side.other.deep
  circle body 15 ink
  circle body 12.5 paper
  circle body (3 + 8 * f.tank) side.color
  circle (body - ⟨3, 4⟩) 2.5 (paper.fade 0.8)

def sketchSwimmer (side : Side) (f : Swim) (p : Vec2) : Sketch Unit := do
  circle p 15 (side.deep.fade 0.45)
  circle (p - ⟨0, 2⟩) 11 (side.shine.fade 0.55)
  circle (p + f.toward * (6 : Float) - ⟨0, 2⟩) 3 paper

def sketchDrop (side : Side) (p : Vec2) : Sketch Unit := do
  circle p 8.5 side.deep
  circle (p - ⟨0, 1⟩) 7 side.color

/-- 登場する絵 -/
pictures where
  /-- 自分 -/
  myPainter (f : Bearing) := sketchPainter .mine f
  /-- 相手 -/
  theirPainter (f : Bearing) := sketchPainter .theirs f
  /-- 潜っている自分 -/
  mySwimmer (f : Swim) := sketchSwimmer .mine f
  /-- 潜っている相手 -/
  theirSwimmer (f : Swim) := sketchSwimmer .theirs f
  /-- 自分のインクの玉 -/
  myDrop (_f : Plain) := sketchDrop .mine
  /-- 相手のインクの玉 -/
  theirDrop (_f : Plain) := sketchDrop .theirs
  /-- 壁の上の面 -/
  wallCap (_f : Plain) := fun p => box p ⟨blockSize + 1, blockSize + 1⟩ wallTop
  /-- 壁の横の面 -/
  wallFoot (_f : Plain) := fun p => box p ⟨blockSize + 1, blockSize + 1⟩ wallSide
end Game
