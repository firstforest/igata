import Game.Bug
import Game.Frog
namespace Game
open Igata

/-- 道の途中 -/
structure Trip where
  /-- 道のり -/
  course : CourseId
  /-- 経過ステップ -/
  clock : Nat
  /-- カエル -/
  frog : Frog
  /-- 跳びたい気持ちの残り -/
  wish : Option Pos
  /-- 虫 -/
  bugs : List Bug
  /-- 残りのしずく -/
  drops : List Spot
  /-- 戻る所 -/
  home : Spot
  /-- 気絶した数 -/
  faints : Nat

namespace Trip
def field (t : Trip) : Field := t.course.course.field

private def bugsOf (course : CourseId) : List Bug := course.course.bugs.map fun (species, spot) => .appear species spot
private def frogAt (home : Spot) : Frog := .falling (.appear home.center)

def start (course : CourseId) : Trip :=
  let c := course.course
  { course, clock := 0, frog := frogAt c.start, wish := none, bugs := bugsOf course, drops := c.drops, home := c.start, faints := 0 }

def revive (t : Trip) : Trip := { t with frog := frogAt t.home, wish := none, bugs := bugsOf t.course, faints := t.faints + 1 }

def gathered (t : Trip) : Nat := t.course.course.drops.length - t.drops.length
end Trip

/-- 着いた時の成績 -/
structure Score where
  /-- かかったステップ -/
  steps : Nat
  /-- 集めたしずく -/
  drops : Nat
  /-- 気絶した数 -/
  faints : Nat

def Trip.score (t : Trip) : Score := { steps := t.clock, drops := t.gathered, faints := t.faints }

/-- 1ステップ進んだ結果 -/
inductive Outcome
  | ongoing (trip : Trip)
  | fainted (trip : Trip) (wait : Pos)
  | arrived (trip : Trip) (wait : Pos)

/-- 場面 -/
machine Phase where
  /-- 道のりを選ぶ -/
  state Choosing where
    /-- 選択中 -/
    focus : CourseId
  /-- 進んでいる -/
  state Playing where
    /-- 道の途中 -/
    trip : Trip
  /-- 気絶している -/
  state Fainted has Timed where
    /-- 止まっている道の途中 -/
    trip : Trip
  /-- 池で喜ぶ -/
  state Arrived has Timed where
    /-- 着いた時の様子 -/
    trip : Trip
  /-- 成績を見る -/
  state Cleared where
    /-- 道のり -/
    course : CourseId
    /-- 成績 -/
    score : Score
  /-- 起動 -/
  entry boot : Choosing := { focus := 0 }
  /-- 選択中を動かす -/
  transition regard (_c : Choosing) (focus : CourseId) : Choosing := { focus }
  /-- 出発する -/
  transition begin (_c : Choosing) (course : CourseId) : Playing := { trip := .start course }
  transition advance (_p : Playing) (o : Outcome) : /-- 進み続ける -/ Playing | /-- 気を失う -/ Fainted | /-- 着く -/ Arrived :=
    match o with
    | .ongoing trip => .playing { trip }
    | .fainted trip left => .fainted { trip, left }
    | .arrived trip left => .arrived { trip, left }
  /-- 道のりを選びに戻る -/
  transition leave (p : Playing) : Choosing := { focus := p.trip.course }
  transition revive (f : Fainted) : /-- 気を失い続ける -/ Fainted | /-- 起き上がる -/ Playing :=
    match f.tick with
    | some f => .fainted f
    | none => .playing { trip := f.trip.revive }
  transition settle (a : Arrived) : /-- 喜ぶ -/ Arrived | /-- 喜び終わる -/ Cleared :=
    match a.tick with
    | some a => .arrived a
    | none => .cleared { course := a.trip.course, score := a.trip.score }
  /-- 次の道のりか、もう一度 -/
  transition begin (_c : Cleared) (course : CourseId) : Playing := { trip := .start course }
  /-- 道のりを選びに戻る -/
  transition leave (c : Cleared) : Choosing drops score := { focus := c.course }

def Phase.trip? : Phase → Option Trip
  | .playing p => some p.trip
  | .fainted f => some f.trip
  | .arrived a => some a.trip
  | .choosing _ | .cleared _ => none

/-- つぶれた虫 -/
structure Squashed where
  /-- 位置 -/
  pos : Vec2
  /-- 虫の種類 -/
  species : Species

def Bug.squashed (b : Bug) : Squashed :=
  { pos := b.pos, species := match b with | .ladybug _ => .ladybug | .hopper _ => .hopper }

/-- 起きたこと -/
inductive Cue
  | look | leave | start | revive
  | jump (foot : Vec2)
  | land (foot : Vec2)
  | spring (foot : Vec2)
  | squash (bugs : List Squashed)
  | gather (drops : List Spot)
  | bloom (bud : Spot)
  | faint (pos : Vec2)
  | arrive
end Game
