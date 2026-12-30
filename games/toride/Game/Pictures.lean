import Game.Troop
import Game.Palette
namespace Game
open Igata Draw

def Side.color : Side → Color | .mine => mineColor | .theirs => theirsColor
def Side.pale : Side → Color | .mine => minePale | .theirs => theirsPale

structure Look where
  flash : Option Color := none

structure Aim where
  dir : Vec2 := ⟨1, 0⟩

structure Plain where

def sketchTroop (side : Side) (kind : Kind) (f : Look) (p : Vec2) : Sketch Unit := do
  let tint := f.flash.getD side.color
  circle (p + ⟨0, 4⟩) 10 (ink.fade 0.4)
  match kind with
  | .worker =>
    circle p 8 tint
    circle p 4 paper
  | .soldier .sword =>
    box p ⟨19, 19⟩ tint 5
    segment (p + ⟨-4, 4⟩) (p + ⟨5, -5⟩) 3 paper
  | .soldier .bow =>
    polygon 3 p 13 tint (-1.5708)
    circle (p + ⟨0, 1⟩) 3 paper

def sketchKeep (side : Side) (f : Look) (p : Vec2) : Sketch Unit := do
  let tint := f.flash.getD side.color
  box (p + ⟨0, 6⟩) ⟨84, 84⟩ (ink.fade 0.5) 12
  box p ⟨80, 80⟩ tint 12
  box p ⟨80, 80⟩ (ink.fade 0.45) 12
  for d in [⟨-30, -30⟩, ⟨30, -30⟩, ⟨-30, 30⟩, (⟨30, 30⟩ : Vec2)] do circle (p + d) 15 tint
  box p ⟨40, 40⟩ tint 8
  box p ⟨16, 22⟩ ink 6

def sketchOre (p : Vec2) : Sketch Unit := do
  for (dx, dy, r) in [(-8.0, 5.0, 9.0), (8.0, 4.0, 10.0), (0.0, -6.0, 11.0)] do
    let q := p + ⟨dx, dy⟩
    polygon 6 (q + ⟨0, 2⟩) (r + 1) (ink.fade 0.5) 0.3
    polygon 6 q r gold 0.3

def sketchArrow (side : Side) (a : Aim) (p : Vec2) : Sketch Unit :=
  segment (p - a.dir * (12 : Float)) p 3 side.pale

/-- 登場する絵 -/
pictures where
  /-- 自分の働き手 -/
  myWorker (f : Look) := sketchTroop .mine .worker f
  /-- 自分の剣兵 -/
  mySword (f : Look) := sketchTroop .mine (.soldier .sword) f
  /-- 自分の弓兵 -/
  myBow (f : Look) := sketchTroop .mine (.soldier .bow) f
  /-- 自分の砦 -/
  myKeep (f : Look) := sketchKeep .mine f
  /-- 自分の矢 -/
  myArrow (a : Aim) := sketchArrow .mine a
  /-- 相手の働き手 -/
  theirWorker (f : Look) := sketchTroop .theirs .worker f
  /-- 相手の剣兵 -/
  theirSword (f : Look) := sketchTroop .theirs (.soldier .sword) f
  /-- 相手の弓兵 -/
  theirBow (f : Look) := sketchTroop .theirs (.soldier .bow) f
  /-- 相手の砦 -/
  theirKeep (f : Look) := sketchKeep .theirs f
  /-- 相手の矢 -/
  theirArrow (a : Aim) := sketchArrow .theirs a
  /-- 鉱石 -/
  ore (_f : Plain) := sketchOre
  /-- 運んでいる鉱石 -/
  nugget (_f : Plain) := fun p => polygon 6 p 6 gold 0.3
end Game
