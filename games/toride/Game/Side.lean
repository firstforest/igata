import Igata
namespace Game
open Igata

/-- 陣営 -/
inductive Side
  /-- 自分 -/
  | mine
  /-- 相手 -/
  | theirs
deriving DecidableEq

def Side.other : Side → Side | .mine => .theirs | .theirs => .mine

/-- 両陣営 -/
structure Both (f : Side → Type) where
  /-- 自分 -/
  mine : f .mine
  /-- 相手 -/
  theirs : f .theirs

instance [Repr (f .mine)] [Repr (f .theirs)] : Repr (Both f) := ⟨fun b _ => "{ mine := " ++ repr b.mine ++ ", theirs := " ++ repr b.theirs ++ " }"⟩

namespace Both
variable {f g : Side → Type}
@[inline] def get (b : @& Both f) : (side : Side) → f side | .mine => b.mine | .theirs => b.theirs
@[inline] def of (make : (side : Side) → f side) : Both f := ⟨make .mine, make .theirs⟩
@[inline] def modify (b : Both f) (side : Side) (change : f side → f side) : Both f :=
  match side with
  | .mine => { b with mine := change b.mine }
  | .theirs => { b with theirs := change b.theirs }
end Both
end Game
