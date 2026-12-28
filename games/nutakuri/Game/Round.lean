import Game.Painter
namespace Game
open Igata

/-- 飛んでいるインク -/
structure Drop has Located, Timed where
  /-- 陣営 -/
  side : Side
  /-- 1ステップに進む分 -/
  stride : Vec2
  /-- 飛ぶ長さ -/
  flight : Pos

/-- 相手の考え -/
machine Rival where
  /-- 行き先を選ぶ -/
  state Choosing
  /-- 塗りに行く -/
  state Heading has Timed where
    /-- 行き先 -/
    goal : Vec2
  /-- 潜って休む -/
  state Resting
  /-- 狙い撃つ -/
  state Hunting has Timed
  /-- 始め -/
  entry wake : Choosing := {}
  /-- 行き先を決める -/
  transition depart (_c : Choosing) (goal : Vec2) (left : Pos) : Heading := { goal, left }
  /-- 休む -/
  transition rest (_c : Choosing) : Resting := {}
  transition press (h : Heading) (arrived : Bool) : /-- 進み続ける -/ Heading | /-- 選び直す -/ Choosing :=
    match arrived, h.tick with
    | false, some h => .heading h
    | _, _ => .choosing {}
  /-- 撃ち返す -/
  transition retaliate (_h : Heading) (left : Pos) : Hunting := { left }
  /-- 狙い始める -/
  transition hunt (_c : Choosing) (left : Pos) : Hunting := { left }
  transition chase (h : Hunting) (sees : Bool) : /-- 狙い続ける -/ Hunting | /-- あきらめる -/ Choosing :=
    match sees, h.tick with
    | true, some h => .hunting h
    | _, _ => .choosing {}
  /-- 考え直す -/
  transition forget (_r : Rival) : Choosing := {}
  transition recover (_r : Resting) (enough : Bool) : /-- 休み続ける -/ Resting | /-- 休み終わる -/ Choosing :=
    if enough then .choosing {} else .resting {}

/-- 引き金。塗り合いの中で押し始めた時だけ引かれる -/
machine Trigger where
  /-- 離している -/
  state Released
  /-- 引いている -/
  state Pulled
  /-- 始め -/
  entry rest : Released := {}
  /-- 引く -/
  transition pull (_r : Released) : Pulled := {}
  /-- 離す -/
  transition release (_p : Pulled) : Released := {}

/-- 塗り合い -/
structure Round where
  /-- 経過ステップ -/
  clock : Nat
  /-- 床 -/
  canvas : Canvas
  /-- 塗り手 -/
  painters : Both fun _ => Painter
  /-- 自分の引き金 -/
  trigger : Trigger
  /-- 相手の考え -/
  rival : Rival
  /-- 飛んでいるインク -/
  drops : Array Drop

def Block.center (b : Block) : Vec2 := ⟨(b.x.val.fastFloat + 0.5) * blockSize, (b.y.val.fastFloat + 0.5) * blockSize⟩

def Side.inward : Side → Vec2 | .mine => ⟨1, 0⟩ | .theirs => ⟨-1, 0⟩

def Round.on (plan : Plan) : Round :=
  { clock := 0, canvas := .of plan, trigger := .released .rest, rival := .choosing .wake, drops := #[]
    painters := .of fun side => .standing (.appear (plan.startOf side).center side.inward) }

def boardTop : Float := 60
def Round.camera (r : @& Round) : Camera := { focus := r.canvas.area.center - ⟨0, boardTop / 2⟩ }

/-- 勝ち負け -/
inductive Verdict
  /-- 勝ち -/
  | won
  /-- 負け -/
  | lost
  /-- 引き分け -/
  | drawn
deriving DecidableEq, Repr

def Tally.verdict (t : Tally) : Verdict := if t.mine > t.theirs then .won else if t.mine < t.theirs then .lost else .drawn

/-- 場面 -/
machine Phase where
  /-- 題名 -/
  state Title
  /-- 塗り合っている -/
  state Playing has Timed where
    /-- 塗り合い -/
    round : Round
  /-- 時間切れ -/
  state Closing has Timed where
    /-- 最後の様子 -/
    round : Round
  /-- 結果 -/
  state Over where
    /-- 最後の様子 -/
    round : Round
  /-- 起動 -/
  entry boot : Title := {}
  /-- 始める -/
  transition begin (_t : Title) (round : Round) (left : Pos) : Playing := { round, left }
  /-- はじめから塗る -/
  transition begin (_p : Playing) (round : Round) (left : Pos) : Playing := { round, left }
  transition advance (p : Playing) (round : Round) : /-- 塗り続ける -/ Playing | /-- 時間が切れる -/ Closing :=
    match p.tick with
    | some p => .playing { p with round }
    | none => .closing { round, left := 90 }
  transition settle (c : Closing) : /-- 待つ -/ Closing | /-- 結果を出す -/ Over :=
    match c.tick with
    | some c => .closing c
    | none => .over { round := c.round }
  /-- もう一度 -/
  transition begin (_o : Over) (round : Round) (left : Pos) : Playing := { round, left }

def Phase.round? : Phase → Option Round
  | .title _ => none
  | .playing p => some p.round
  | .closing c => some c.round
  | .over o => some o.round

/-- 起きたこと -/
inductive Cue
  | start | dry | sink | surface | filled | hurry | closed
  | shoot (side : Side)
  | splat (splats : Array Splat)
  | ripple (side : Side) (place : Vec2)
  | smeared (side : Side)
  | burst (side : Side) (place : Vec2)
  | returned (side : Side)
  | result (verdict : Verdict)
end Game
