import Igata.Basic
import Igata.Trait
namespace Igata

/-- 位置を持つ -/
trait Located where
  /-- 位置 -/
  pos : Vec2
  /-- そこへ移る -/
  action moveTo (_s : Self) (p : Vec2) : Self := { pos := p }
  /-- いまの場所からずらす -/
  action moveBy (s : Self) (d : Vec2) : Self := { pos := s.pos + d }

namespace Located
variable {α β : Type} [Located α] [Located β]
@[inline] def dist (a : α) (b : β) : Float := Vec2.dist (pos a) (pos b)
@[inline] def aim (a : α) (b : β) : Vec2 := (pos b - pos a).unit
@[inline] def approach (a : α) (goal : Vec2) (step : Float) : α := moveTo a ((pos a).toward goal step)
end Located

/-- 残り時間を持つ -/
trait Timed where
  /-- 残り時間 -/
  left : Pos
  /-- 1ステップ進める -/
  action tick (s : Self) : Option Self := s.left.pred?.map fun left => { left }

@[inline] def Timed.advance [Timed α] (xs : Array α) : Array α := xs.filterMap tick
end Igata
