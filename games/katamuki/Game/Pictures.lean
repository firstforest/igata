import Igata
import Game.Palette
namespace Game
open Igata Draw

structure Fitted where
  tile : Float := 60

def sketchFloor (f : Fitted) (p : Vec2) : Sketch Unit := box p ⟨f.tile * 0.94, f.tile * 0.94⟩ floor (f.tile * 0.12)

def sketchWall (f : Fitted) (p : Vec2) : Sketch Unit := do
  box p ⟨f.tile * 1.02, f.tile * 1.02⟩ wallSide (f.tile * 0.1)
  box (p + ⟨0, f.tile * -0.06⟩) ⟨f.tile * 0.96, f.tile * 0.88⟩ wall (f.tile * 0.12)

def sketchPit (f : Fitted) (p : Vec2) : Sketch Unit := do
  circle p (f.tile * 0.4) (shadow.fade 0.55)
  circle (p + ⟨0, f.tile * 0.04⟩) (f.tile * 0.34) shadow

def sketchGoal (tint : Color) (f : Fitted) (p : Vec2) : Sketch Unit := do
  circle p (f.tile * 0.36) (tint.fade 0.18)
  circle p (f.tile * 0.36) tint (f.tile * 0.08)

def sketchBall (tint : Color) (f : Fitted) (p : Vec2) : Sketch Unit := do
  circle (p + ⟨0, f.tile * 0.07⟩) (f.tile * 0.29) (shadow.fade 0.45)
  circle p (f.tile * 0.28) tint
  circle (p + ⟨f.tile * -0.09, f.tile * -0.1⟩) (f.tile * 0.07) (shine.fade 0.85)

def sketchRock (f : Fitted) (p : Vec2) : Sketch Unit := do
  box (p + ⟨0, f.tile * 0.07⟩) ⟨f.tile * 0.66, f.tile * 0.62⟩ (shadow.fade 0.45) (f.tile * 0.18)
  box p ⟨f.tile * 0.64, f.tile * 0.6⟩ stone (f.tile * 0.18)
  segment (p + ⟨f.tile * -0.14, f.tile * -0.1⟩) (p + ⟨f.tile * 0.08, f.tile * -0.14⟩) (f.tile * 0.06) (shine.fade 0.4)

/-- 登場する絵 -/
pictures where
  /-- 青い玉 -/
  blueBall (f : Fitted) := sketchBall blue f
  /-- 赤い玉 -/
  redBall (f : Fitted) := sketchBall red f
  /-- 岩 -/
  rock (f : Fitted) := sketchRock f
  /-- 青いゴール -/
  blueGoal (f : Fitted) := sketchGoal blue f
  /-- 赤いゴール -/
  redGoal (f : Fitted) := sketchGoal red f
  /-- 穴 -/
  pit (f : Fitted) := sketchPit f
  /-- 壁 -/
  block (f : Fitted) := sketchWall f
  /-- 床 -/
  slab (f : Fitted) := sketchFloor f
end Game
