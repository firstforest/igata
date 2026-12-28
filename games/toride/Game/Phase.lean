import Game.Troop
import Game.Tuning
namespace Game
open Igata

/-- 作る所 -/
machine Forge where
  /-- 休み -/
  state Cold
  /-- 作っている -/
  state Working has Timed where
    /-- 作っている物 -/
    making : Kind
    /-- 順番待ち -/
    waiting : List Kind
  /-- 建つ -/
  entry build : Cold := {}
  /-- 作り始める -/
  transition begin (_c : Cold) (kind : Kind) : Working := { making := kind, waiting := [], left := kind.toil }
  /-- 順番に加える -/
  transition enqueue (w : Working) (kind : Kind) : Working := { w with waiting := w.waiting ++ [kind] }
  transition hammer (w : Working) : /-- 作り進める -/ Working | /-- 作り終わる -/ Cold :=
    match w.tick, w.waiting with
    | some w, _ => .working w
    | none, [] => .cold {}
    | none, kind :: waiting => .working { making := kind, waiting, left := kind.toil }

def Forge.waitingMost : Nat := 4

/-- とりで -/
structure Keep has Living, Striking where
  /-- 作る所 -/
  forge : Forge

/-- 軍 -/
structure Army (names foes : Array Nat) where
  /-- 駒 -/
  units : Crowd names (Troop foes)
  /-- とりで -/
  keep : Keep
  /-- たくわえ -/
  gold : Nat

/-- 両陣営の名簿 -/
abbrev Names := Both fun _ => Array Nat

/-- 狙う相手 -/
inductive Mark (names : Array Nat)
  /-- 駒 -/
  | unit (ref : Ref names)
  /-- とりで -/
  | keep

/-- 矢 -/
structure Shot (targets : Array Nat) has Located where
  /-- 狙う相手 -/
  mark : Mark targets
  /-- 威力 -/
  power : Nat

/-- 囲む手 -/
machine Grip where
  /-- 離している -/
  state Loose
  /-- 囲んでいる -/
  state Stretching where
    /-- 始めの場所 -/
    start : Vec2
    /-- 今の場所 -/
    now : Vec2
  /-- 始め -/
  entry empty : Loose := {}
  /-- 押す -/
  transition press (_l : Loose) (place : Vec2) : Stretching := { start := place, now := place }
  /-- 広げる -/
  transition stretch (s : Stretching) (place : Vec2) : Stretching := { s with now := place }
  /-- 離す -/
  transition release (_s : Stretching) : Loose := {}

/-- 手元 -/
structure Desk where
  /-- 囲む手 -/
  grip : Grip
  /-- 見ている所 -/
  eye : Vec2
  /-- 進み方 -/
  manner : Manner

/-- 相手の考え -/
machine Rival where
  /-- 兵を集める -/
  state Gathering where
    /-- 攻めた回数 -/
    waves : Nat
  /-- 攻めている -/
  state Attacking has Timed where
    /-- 攻めた回数 -/
    waves : Nat
  /-- 始め -/
  entry wake : Gathering := { waves := 0 }
  /-- 攻める -/
  transition launch (g : Gathering) : Attacking := { waves := g.waves + 1, left := 1500 }
  transition wait (a : Attacking) : /-- 攻め続ける -/ Attacking | /-- 次に備える -/ Gathering :=
    match a.tick with
    | some a => .attacking a
    | none => .gathering { waves := a.waves }

/-- 戦い -/
structure Battle where
  /-- 経過ステップ -/
  clock : Nat
  /-- 名簿 -/
  names : Names
  /-- 軍 -/
  armies : Both fun side => Army (names.get side) (names.get side.other)
  /-- 放った矢 -/
  shots : Both fun side => Array (Shot (names.get side.other))
  /-- 選んでいる駒 -/
  chosen : Array (Ref names.mine)
  /-- 手元 -/
  desk : Desk
  /-- 相手の考え -/
  rival : Rival
  /-- 次の通し番号 -/
  nextName : Nat

/-- 勝ち負け -/
inductive Verdict
  /-- 勝ち -/
  | won
  /-- 負け -/
  | lost
deriving DecidableEq

/-- 1ステップの結果 -/
inductive Outcome
  | ongoing (battle : Battle)
  | settled (battle : Battle) (verdict : Verdict)

/-- 場面 -/
machine Phase where
  /-- 題名 -/
  state Title
  /-- 戦っている -/
  state Playing where
    /-- 戦い -/
    battle : Battle
  /-- 終わり -/
  state Over where
    /-- 最後の様子 -/
    battle : Battle
    /-- 勝ち負け -/
    verdict : Verdict
  /-- 起動 -/
  entry boot : Title := {}
  /-- 始める -/
  transition begin (_t : Title) (battle : Battle) : Playing := { battle }
  transition advance (_p : Playing) (o : Outcome) : /-- 戦い続ける -/ Playing | /-- 決着がつく -/ Over :=
    match o with
    | .ongoing battle => .playing { battle }
    | .settled battle verdict => .over { battle, verdict }
  /-- 題名へ戻る -/
  transition leave (_o : Over) : Title := {}

def Phase.battle? : Phase → Option Battle
  | .title _ => none
  | .playing p => some p.battle
  | .over o => some o.battle

/-- 起きたこと -/
inductive Cue
  | start | choose | queued | refused | shoot | income | born | won | lost
  | order (place : Vec2)
  | wound (side : Side) (names : Array Nat)
  | keepHurt (side : Side)
  | fallen (units : Array Fallen)
end Game
