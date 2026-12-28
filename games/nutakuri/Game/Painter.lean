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

abbrev stainLimit : Nat := 100

/-- 浴びたインク。上限に届く値は無い -/
abbrev Stain := Fin stainLimit

namespace Stain
def clean : Stain := ⟨0, by decide⟩
def add? (s : Stain) (more : Nat) : Option Stain := if h : s.val + more < stainLimit then some ⟨s.val + more, h⟩ else none
def wash (s : Stain) (less : Nat) : Stain := ⟨s.val - less, by omega⟩
def share (s : Stain) : Float := s.val.fastFloat / stainLimit.fastFloat
end Stain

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

/-- 相手のインクを浴びる -/
trait Stained where
  /-- 浴びたインク -/
  stain : Stain
  /-- 洗い落とす -/
  action rinse (s : Self) (less : Nat) : Self := { stain := s.stain.wash less }

/-- 塗り手 -/
machine Painter where
  /-- 立っている -/
  state Standing has Located, Inked, Facing, Reloading, Stained
  /-- 潜っている -/
  state Submerged has Located, Inked, Facing, Reloading, Stained
  /-- はじけている -/
  state Burst has Timed
  /-- 現れる -/
  entry appear (pos facing : Vec2) : Standing := { pos, tank := .full, facing, cooldown := none, stain := .clean }
  /-- 撃つ -/
  transition shoot (s : Standing) (left : Tank) (rest : Pos) : Standing := { s with tank := left, cooldown := some rest }
  transition smear (s : Standing) (more : Nat) (away : Pos) : /-- インクを浴びる -/ Standing | /-- はじける -/ Burst :=
    match s.stain.add? more with
    | some stain => .standing { s with stain }
    | none => .burst { left := away }
  /-- 潜る -/
  transition sink (s : Standing) (side : Side) (canvas : Canvas) (_onOwn : canvas.at s.pos = .floor (some side)) : Submerged :=
    { pos := s.pos, tank := s.tank, facing := s.facing, cooldown := s.cooldown, stain := s.stain }
  /-- 浮かぶ -/
  transition surface (s : Submerged) : Standing := { pos := s.pos, tank := s.tank, facing := s.facing, cooldown := s.cooldown, stain := s.stain }
  transition gather (b : Burst) (home facing : Vec2) : /-- 戻るのを待つ -/ Burst | /-- 戻る -/ Standing :=
    match b.tick with
    | some b => .burst b
    | none => .standing { pos := home, tank := .full, facing, cooldown := none, stain := .clean }

/-- 床にいる塗り手の様子 -/
structure Body where
  pos : Vec2
  facing : Vec2
  tank : Tank
  stain : Stain

def Painter.body? : Painter → Option Body
  | .standing s => some { pos := s.pos, facing := s.facing, tank := s.tank, stain := s.stain }
  | .submerged s => some { pos := s.pos, facing := s.facing, tank := s.tank, stain := s.stain }
  | .burst _ => none
end Game
