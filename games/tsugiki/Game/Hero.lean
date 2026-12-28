import Igata
import Game.Traits
import Game.Canopy
namespace Game
open Igata

namespace Arsenal
def might (a : Arsenal) : Nat := 6 * 13 ^ a.power / 10 ^ a.power
def volley (a : Arsenal) : Nat := min a.shot 40
def blades (a : Arsenal) : Nat := min a.blade 24
end Arsenal

/-- 主人公 -/
structure Hero has Located, Living, Pushable where
  /-- 向き -/
  facing : Vec2
  /-- 無敵の残り -/
  guard : Option Pos

namespace Hero
def fresh : Hero := { pos := .zero, drift := .zero, facing := ⟨1, 0⟩, health := .full 10, guard := none }

def suffer (h : Hero) (hit : Hit) : Option Hero :=
  let felt := if h.guard.isSome then Hit.none else hit
  (withstand h felt).map fun h => { h with guard := if felt.power > 0 then some 45 else h.guard.bind (·.pred?) }

def flourish (h : Hero) (blooms : Array Bloom) : Hero :=
  let gained := blooms.foldl (init := 0) fun n b => if b.skill = .vigor then n + 5 * b.times else n
  if gained = 0 then h else { h with health := h.health.grow gained }
end Hero
end Game
