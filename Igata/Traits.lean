import Igata.Basic
import Igata.Trait
/-! どのゲームでも使う性質。 -/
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
/-- 2つの間の距離 -/
@[inline] def dist (a : α) (b : β) : Float := Vec2.dist (pos a) (pos b)
/-- `a` から見た `b` の向き。長さは1 -/
@[inline] def aim (a : α) (b : β) : Vec2 := (pos b - pos a).unit
/-- 目標へ、最大 `step` だけ近づく -/
@[inline] def approach (a : α) (goal : Vec2) (step : Float) : α := moveTo a ((pos a).toward goal step)
end Located

/-- 残り時間を持つ -/
trait Timed where
  /-- 残り時間 -/
  left : Pos
  /-- 1ステップ進める。尽きたら `none` で、呼び手は必ず尽きた場合を書く -/
  action tick (s : Self) : Option Self := s.left.pred?.map fun left => { left }

/-- 全員の時間を1ステップ進めて、尽きた物を除く。 -/
@[inline] def Timed.advance [Timed α] (xs : Array α) : Array α := xs.filterMap tick
end Igata
