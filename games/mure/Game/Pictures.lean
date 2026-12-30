import Igata
import Game.Palette
namespace Game
open Igata Draw

structure Face where
  toward : Float := 0
  flash : Option Color := none

def Face.tint (f : Face) (c : Color) : Color := f.flash.getD c

inductive Posture
  | walking
  | bracing (share : Float)
  | rushing (toward : Float)
  | resting

structure BruteFace extends Face where
  posture : Posture := .walking

structure SpitterFace extends Face where
  swell : Float := 0

structure Spin where
  angle : Float := 0

structure Thrust where
  dir : Vec2 := ⟨1, 0⟩

structure Plain where

def sketchGrunt (f : Face) (p : Vec2) : Sketch Unit := do
  circle p 11 (f.tint berry)
  circle (p + Vec2.polar 4 f.toward) 3.5 ink

def sketchBrute (f : BruteFace) (p : Vec2) : Sketch Unit := do
  match f.posture with
  | .walking => box p ⟨34, 34⟩ (f.tint crimson) 6 f.toward
  | .bracing k => box p ⟨34 - 6 * k, 34 + 6 * k⟩ (f.tint alarm) 6 f.toward
  | .rushing toward => box p ⟨46, 26⟩ (f.tint flare) 8 toward
  | .resting => box p ⟨32, 32⟩ (f.tint dusk) 6 f.toward
  circle (p + Vec2.polar 7 f.toward) 5 ink

def sketchSpitter (f : SpitterFace) (p : Vec2) : Sketch Unit := do
  circle p (13 + 7 * f.swell) (f.tint moss)
  circle (p + Vec2.polar (8 + 5 * f.swell) f.toward) (4 + 3 * f.swell) ink

def sketchMender (f : Face) (p : Vec2) : Sketch Unit := do
  circle p 13 (f.tint paper)
  box p ⟨14, 4⟩ rose
  box p ⟨4, 14⟩ rose

def sketchBomb (f : Face) (p : Vec2) : Sketch Unit := do
  circle p 13 (f.tint slate)
  circle (p + ⟨0, -13⟩) 4 gold

def sketchHero (f : Face) (p : Vec2) : Sketch Unit := do
  circle p 13 (f.tint mint)
  circle (p + Vec2.polar 5 f.toward + ⟨0, -2⟩) 4 ink

def sketchBlade (s : Spin) (p : Vec2) : Sketch Unit := do
  polygon 4 p 15 paper s.angle
  circle p 5 mint

/-- 登場する絵 -/
pictures where
  /-- 主人公 -/
  hero (f : Face) := sketchHero f
  /-- 回る刃 -/
  blade (s : Spin) := sketchBlade s
  /-- 弾 -/
  bullet (_f : Plain) := fun p => circle p 5 gold
  /-- 氷の弾 -/
  iceBullet (_f : Plain) := fun p => circle p 5 ice
  /-- 毒の弾 -/
  toxicBullet (_f : Plain) := fun p => circle p 5 toxic
  /-- 貫く槍 -/
  spear (t : Thrust) := fun p => segment (p - t.dir * (22 : Float)) (p + t.dir * (22 : Float)) 6 paper
  /-- ザコ -/
  grunt (f : Face) := sketchGrunt f
  /-- すばしこい敵 -/
  swift (f : Face) := fun p => polygon 3 p 13 (f.tint amber) f.toward
  /-- 突進型 -/
  brute (f : BruteFace) := sketchBrute f
  /-- 毒吐き -/
  spitter (f : SpitterFace) := sketchSpitter f
  /-- 癒し手 -/
  mender (f : Face) := sketchMender f
  /-- 爆弾 -/
  bomb (f : Face) := sketchBomb f
  /-- 毒の玉 -/
  glob (_f : Plain) := fun p => circle p 7 toxic
  /-- 小さい経験値の石 -/
  gem (s : Spin) := fun p => polygon 4 p 5 mint s.angle
  /-- 大きい経験値の石 -/
  bigGem (s : Spin) := fun p => polygon 4 p 9 gold s.angle
end Game
