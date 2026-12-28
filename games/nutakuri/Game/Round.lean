import Game.Painter
namespace Game
open Igata

/-- 飛んでいるインク -/
structure Drop has Located, Timed where
  /-- 陣営 -/
  side : Side
  /-- 1ステップに進む分 -/
  stride : Vec2
  /-- 飛ぶ長さ -/
  flight : Pos

/-- 落ちたインク -/
structure Splat where
  /-- 陣営 -/
  side : Side
  /-- 落ちた所 -/
  center : Vec2
  /-- 広がり -/
  radius : Float

/-- 塗り合い -/
structure Round where
  /-- 経過ステップ -/
  clock : Nat
  /-- 床 -/
  canvas : Canvas
  /-- 塗り手 -/
  painter : Painter
  /-- 飛んでいるインク -/
  drops : Array Drop

def Plan.startPlace (p : Plan) : Vec2 := ⟨(p.start.x.val.fastFloat + 0.5) * blockSize, (p.start.y.val.fastFloat + 0.5) * blockSize⟩

def Round.on (plan : Plan) : Round :=
  { clock := 0, canvas := .of plan, painter := .standing (.appear plan.startPlace), drops := #[] }

def boardTop : Float := 60
def Round.camera (r : @& Round) : Camera := { focus := r.canvas.area.center - ⟨0, boardTop / 2⟩ }

/-- 起きたこと -/
inductive Cue
  | again | shoot | dry | sink | surface | filled
  | splat (splats : Array Splat)
  | ripple (place : Vec2)
end Game
