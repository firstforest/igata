import Game.Effects
namespace Game
open Igata

/-- 道のりごとの一番良い成績 -/
structure Best where
  /-- いちばん短いステップ -/
  steps : Nat
  /-- いちばん多いしずく -/
  drops : Nat

/-- これまでの成績 -/
structure Album where
  /-- 道のりごとの成績 -/
  best : Vector (Option Best) courseCount

namespace Album
def blank : Album := { best := .replicate courseCount none }
def bestOf (a : Album) (course : CourseId) : Option Best := a.best[course]
def record (a : Album) (course : CourseId) (s : Score) : Album :=
  let better : Best := match a.bestOf course with
    | some old => { steps := min old.steps s.steps, drops := max old.drops s.drops }
    | none => { steps := s.steps, drops := s.drops }
  { best := a.best.set course (some better) }
end Album

/-- 世界 -/
structure World where
  /-- 場面 -/
  phase : Phase
  /-- これまでの成績 -/
  album : Album
  /-- 演出 -/
  effects : Effects
end Game
