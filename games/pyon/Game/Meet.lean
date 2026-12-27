import Game.Move
namespace Game
open Igata

variable [Tuning]

/-- 無事か -/
inductive Fate
  /-- 無事 -/
  | safe
  /-- 気絶する -/
  | faints
  /-- 池に着く -/
  | arrives
deriving DecidableEq

/-- 触れた結果 -/
structure Met where
  /-- カエル -/
  frog : Frog
  /-- 残りの虫 -/
  bugs : List Bug
  /-- つぶした虫 -/
  squashed : List Squashed
  /-- 残りのしずく -/
  drops : List Spot
  /-- 集めたしずく -/
  gathered : List Spot
  /-- 咲いたつぼみ -/
  bloomed : Option Spot
  /-- 無事か -/
  fate : Fate

def overlap (a halfA b halfB : Vec2) : Bool := (a.x - b.x).abs < halfA.x + halfB.x && (a.y - b.y).abs < halfA.y + halfB.y

def Field.pricks (f : Field) (pos : Vec2) : Bool :=
  let inner : Vec2 := ⟨Frog.half.x - 6, Frog.half.y⟩
  f.under inner (pos + ⟨0, -14⟩) (· = .thorn)

def Frog.stomps (frog : Frog) (bug : Bug) : Bool :=
  match frog with
  | .falling f => (Frog.foot f.pos).y < bug.pos.y + 8
  | .standing _ | .rising _ => false

/-- 触れる -/
stage meet (trip : @& Trip) (moved : @& Moved) (swarm : @& Swarm) : Met :=
  let pos := moved.frog.pos
  let near (spot : Spot) (reach : Vec2) : Bool := overlap pos Frog.half spot.center reach
  let (touched, away) := swarm.bugs.partition fun b => overlap pos Frog.half b.pos ⟨Bug.half.x - 2, Bug.half.y - 1⟩
  let (stomped, biting) := touched.partition moved.frog.stomps
  let (gathered, drops) := trip.drops.partition (near · ⟨12, 14⟩)
  let frog := match moved.frog with
    | .falling f => if stomped.isEmpty then moved.frog else .rising (f.bounce f.pos stompSpeed.val)
    | _ => moved.frog
  let fell := pos.y > trip.field.size.y + tile
  let hurt := stomped.isEmpty && !biting.isEmpty
  let fate := if fell || hurt || trip.field.pricks pos then .faints else if near trip.course.course.goal ⟨10, 20⟩ then .arrives else .safe
  { frog, squashed := stomped.map Bug.squashed, bugs := away ++ (if stomped.isEmpty then [] else biting), gathered, drops, fate
    bloomed := trip.course.course.buds.find? fun bud => trip.home.x < bud.x && near bud ⟨12, 160⟩ }

/-- 決まる -/
stage judge (trip : @& Trip) (moved : @& Moved) (met : @& Met) : Outcome :=
  let trip := { trip with clock := moved.clock, frog := met.frog, wish := moved.wish, bugs := met.bugs, drops := met.drops, home := met.bloomed.getD trip.home }
  match met.fate with
  | .safe => .ongoing trip
  | .faints => .fainted trip 60
  | .arrives => .arrived trip 110

/-- 知らせる -/
stage signal (moved : @& Moved) (met : @& Met) : Array Cue :=
  let when (b : Bool) (c : Cue) : List Cue := if b then [c] else []
  (moved.feet ++ when (!met.squashed.isEmpty) (.squash met.squashed) ++ when (!met.gathered.isEmpty) (.gather met.gathered)
    ++ met.bloomed.toList.map Cue.bloom ++ when (met.fate = .faints) (.faint moved.frog.pos) ++ when (met.fate = .arrives) .arrive).toArray

/-- 1ステップ -/
flow stepTrip : Action → Trip → Outcome × Array Cue :=
  move → crawl → meet → judge → signal
end Game
