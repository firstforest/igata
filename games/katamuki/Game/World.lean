import Game.Effects
namespace Game
open Igata

/-- 解けた面 -/
structure Progress where
  /-- 面ごとの最少の手数 -/
  best : Vector (Option Pos) levelCount

namespace Progress
def none : Progress := { best := .replicate levelCount .none }
def bestOf (p : Progress) (level : LevelId) : Option Pos := p.best[level]
def record (p : Progress) (level : LevelId) (moves : Pos) : Progress :=
  { best := p.best.set level (some (match p.bestOf level with | some old => if old.val ≤ moves.val then old else moves | .none => moves)) }
end Progress

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- 解けた面 -/
  progress : Progress
  /-- 演出 -/
  effects : Effects
end Game
