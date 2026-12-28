import Game.Traits
namespace Game
open Igata

/-- 跳び方 -/
inductive Leap
  /-- 自分で跳ぶ -/
  | jump
  /-- はね返る -/
  | bounce
deriving DecidableEq

/-- カエル -/
machine Frog where
  /-- 立っている -/
  state Standing has Located, Runner where
    /-- 立っている物 -/
    on : Footing
  /-- 上がっている -/
  state Rising has Located, Runner where
    /-- 上がる速さ -/
    speed : Float
    /-- 跳び方 -/
    leap : Leap
  /-- 落ちている -/
  state Falling has Located, Runner where
    /-- 落ちる速さ -/
    speed : Float
    /-- まだ跳べる残り -/
    grace : Option Pos
  /-- 現れる -/
  entry appear (pos : Vec2) : Falling := { pos, facing := .right, run := 0, speed := 0, grace := none }
  /-- 立ち続ける -/
  transition stay (s : Standing) (pos : Vec2) (on : Footing) : Standing := { s with pos, on }
  /-- 跳ぶ -/
  transition jump (s : Standing) (speed : Float) : Rising drops on := { pos := s.pos, facing := s.facing, run := s.run, speed, leap := .jump }
  /-- はね返る -/
  transition bounce (s : Standing) (pos : Vec2) (speed : Float) : Rising drops on := { pos, facing := s.facing, run := s.run, speed, leap := .bounce }
  /-- 足を踏み外す -/
  transition slip (s : Standing) (pos : Vec2) (grace : Pos) : Falling drops on := { pos, facing := s.facing, run := s.run, speed := 0, grace := some grace }
  transition climb (r : Rising) (pos : Vec2) (speed : Float) : /-- 上がる -/ Rising | /-- 頂点を過ぎる -/ Falling :=
    if speed > 0 then .rising { r with pos, speed } else .falling { pos, facing := r.facing, run := r.run, speed := 0, grace := none }
  /-- 頭をぶつける -/
  transition bump (r : Rising) (pos : Vec2) : Falling drops leap := { pos, facing := r.facing, run := r.run, speed := 0, grace := none }
  /-- 落ちる -/
  transition drop (f : Falling) (pos : Vec2) (speed : Float) : Falling := { f with pos, speed, grace := f.grace.bind Pos.pred? }
  /-- 踏み外した直後に跳ぶ -/
  transition jump (f : Falling) (_inTime : f.grace.isSome) (speed : Float) : Rising := { pos := f.pos, facing := f.facing, run := f.run, speed, leap := .jump }
  /-- 着地する -/
  transition land (f : Falling) (pos : Vec2) (on : Footing) : Standing drops speed, grace := { pos, facing := f.facing, run := f.run, on }
  /-- はね返る -/
  transition bounce (f : Falling) (pos : Vec2) (speed : Float) : Rising drops grace := { pos, facing := f.facing, run := f.run, speed, leap := .bounce }

namespace Frog
def half : Vec2 := ⟨13, 15⟩

def pos : Frog → Vec2 | .standing s => s.pos | .rising r => r.pos | .falling f => f.pos
def facing : Frog → LeftRight | .standing s => s.facing | .rising r => r.facing | .falling f => f.facing
def run : Frog → Float | .standing s => s.run | .rising r => r.run | .falling f => f.run
end Frog
end Game
