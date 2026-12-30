import Game.Enemy
import Game.Move
import Game.Palette
namespace Game
open Igata Draw

structure Face where
  toward : Float := 0
  flash : Option Color := none

structure Spin where
  angle : Float := 0

structure Rounded where
  radius : Float := 15

structure Plain where

def Body.color : Body → Color | .grunt => berry | .swift => amber | .brute => crimson

def sketchBody (body : Body) (f : Face) (p : Vec2) : Sketch Unit := do
  let color := f.flash.getD body.color
  match body with
  | .grunt => circle p body.radius color
  | .swift => polygon 3 p (body.radius + 3) color f.toward
  | .brute => box p ⟨42, 42⟩ color 9 f.toward
  circle (p + Vec2.polar (body.radius * 0.4) f.toward) (body.radius * 0.28) ink

def sketchHero (f : Face) (p : Vec2) : Sketch Unit := do
  circle p 13 leaf
  circle (p + Vec2.polar 5 f.toward + ⟨0, -2⟩) 4 ink

def sketchFruit (p : Vec2) : Sketch Unit := do
  circle p 9 fruitRed
  segment (p + ⟨0, -8⟩) (p + ⟨4, -15⟩) 3 leaf

def sketchSecret (f : Rounded) (p : Vec2) : Sketch Unit := do
  circle p f.radius panel
  circle p f.radius bloomed (f.radius / 7)
  text "？" p (f.radius * 1.2) bloomed

/-- 登場する絵 -/
pictures where
  /-- 主人公 -/
  hero (f : Face) := sketchHero f
  /-- 回る刃 -/
  blade (s : Spin) := fun p => polygon 4 p 14 steel s.angle
  /-- 弾 -/
  bullet (_f : Plain) := fun p => circle p shotRadius steel
  /-- ザコ -/
  grunt (f : Face) := sketchBody .grunt f
  /-- すばしこい敵 -/
  swift (f : Face) := sketchBody .swift f
  /-- 大きい敵 -/
  brute (f : Face) := sketchBody .brute f
  /-- 木の実 -/
  fruit (_f : Plain) := sketchFruit
  /-- 小さい経験値の石 -/
  gem (s : Spin) := fun p => polygon 4 p 5 dew s.angle
  /-- 大きい経験値の石 -/
  bigGem (s : Spin) := fun p => polygon 4 p 9 dew s.angle
  /-- 中身の分からない部品 -/
  secret (f : Rounded) := sketchSecret f
end Game
