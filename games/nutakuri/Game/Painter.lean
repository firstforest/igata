import Game.Canvas
namespace Game
open Igata

abbrev tankSize : Nat := 600

/-- インクの残り -/
abbrev Tank := Fin (tankSize + 1)

namespace Tank
def full : Tank := Fin.last _
def refill (t : Tank) (gain : Nat) : Tank := ⟨min (t.val + gain) tankSize, by omega⟩
def spend? (t : Tank) (cost : Nat) : Option Tank := if cost ≤ t.val then some ⟨t.val - cost, by omega⟩ else none
def share (t : Tank) : Float := t.val.fastFloat / tankSize.fastFloat
end Tank

/-- インクを持つ -/
trait Inked where
  /-- インクの残り -/
  tank : Tank
  /-- インクが戻る -/
  action refill (s : Self) (gain : Nat) : Self := { tank := s.tank.refill gain }

/-- 向きを持つ -/
trait Facing where
  /-- 向き -/
  facing : Vec2
  /-- 向きを変える -/
  action face (_s : Self) (dir : Vec2) : Self := { facing := dir }

/-- 次の1発を待つ -/
trait Reloading where
  /-- 次に撃てるまで -/
  cooldown : Option Pos
  /-- 構え直す -/
  action ready (s : Self) : Self := { cooldown := s.cooldown.bind (·.pred?) }

/-- 塗り手 -/
machine Painter where
  /-- 立っている -/
  state Standing has Located, Inked, Facing, Reloading
  /-- 潜っている -/
  state Submerged has Located, Inked, Facing, Reloading
  /-- 現れる -/
  entry appear (pos facing : Vec2) : Standing := { pos, tank := .full, facing, cooldown := none }
  /-- 撃つ -/
  transition shoot (s : Standing) (left : Tank) (rest : Pos) : Standing := { s with tank := left, cooldown := some rest }
  /-- 潜る -/
  transition sink (s : Standing) (side : Side) (canvas : Canvas) (_onOwn : canvas.at s.pos = .floor (some side)) : Submerged :=
    { pos := s.pos, tank := s.tank, facing := s.facing, cooldown := s.cooldown }
  /-- 浮かぶ -/
  transition surface (s : Submerged) : Standing := { pos := s.pos, tank := s.tank, facing := s.facing, cooldown := s.cooldown }

namespace Painter
def pos : Painter → Vec2 | .standing s => s.pos | .submerged s => s.pos
def facing : Painter → Vec2 | .standing s => s.facing | .submerged s => s.facing
def tank : Painter → Tank | .standing s => s.tank | .submerged s => s.tank
end Painter
end Game
