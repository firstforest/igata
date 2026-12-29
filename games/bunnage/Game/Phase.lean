import Game.Body
import Game.Actions
namespace Game
open Igata

/-- 主人公 -/
structure Hero has Located, Living, Pushable where
  /-- 向き -/
  facing : Vec2
  /-- レベル -/
  level : Level
  /-- 経験値 -/
  xp : Nat
  /-- 無敵の残り -/
  guard : Option Pos

namespace Hero
def atLevel (level : Level) (pos : Vec2) : Hero :=
  { pos, level, health := .full level.health, drift := .zero, facing := ⟨1, 0⟩, xp := 0, guard := none }
def grown (h : Hero) (level : Level) : Hero := { h with level, health := .full level.health, xp := h.xp - h.level.toNext }
end Hero

/-- 生え直しを待つ所 -/
structure Sprout has Timed where
  /-- 生える所 -/
  id : SeedId

/-- 爆発 -/
structure Blast has Located where
  /-- 届く長さ -/
  reach : Float
  /-- 威力 -/
  power : Nat

/-- 落ちた所 -/
structure Landing has Located where
  /-- 体の大きさ -/
  size : Float

def Level.view (l : Level) : Float := 1.06 - 0.06 * l.val.fastFloat
def Hero.gaze (h : Hero) : Vec2 := h.pos + h.facing * (40 : Float)
def Hero.watched (h : Hero) : Camera := { focus := h.gaze, zoom := h.level.view }
def Hero.chasedBy (h : Hero) (eye : Camera) : Camera :=
  { eye with zoom := eye.zoom + (h.level.view - eye.zoom) * 0.05 }.follow h.gaze (x := { rate := 0.09 }) (y := { rate := 0.09 })

/-- 群れの様子 -/
inductive Tide
  /-- 静か -/
  | still
  /-- 押し寄せる -/
  | surging

/-- 戦い -/
structure Battle where
  /-- 経過ステップ -/
  clock : Nat
  /-- 主人公 -/
  hero : Hero
  /-- 名簿 -/
  names : Array Nat
  /-- 体 -/
  bodies : Crowd names (Body names)
  /-- 生え直し -/
  sprouts : Array Sprout
  /-- 起きる爆発 -/
  blasts : Array Blast
  /-- 地形 -/
  terrain : Terrain
  /-- 見ている所 -/
  eye : Camera
  /-- 狙い -/
  aiming : Aiming
  /-- 投げた次に掴む押し方 -/
  awaiting : Option Pull
  /-- 群れ -/
  tide : Tide
  /-- 倒した数 -/
  toppled : Nat
  /-- 次の通し番号 -/
  nextName : Nat

def Battle.felled (b : Battle) : Nat := b.toppled + (b.bodies.filterMap fun body => if body.isBlown then some () else none).size

def Battle.with (hero : Hero) (plants : Array Plant) (tide : Tide := .still) : Battle :=
  { clock := 0, hero, names := .range plants.size, bodies := (Crowd.numbered plants).map (·.body), sprouts := #[], blasts := #[], terrain := .untouched, eye := hero.watched, aiming := .ahead none, awaiting := none, tide, toppled := 0, nextName := plants.size }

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
  /-- 遊んでいる -/
  state Playing where
    /-- 戦い -/
    battle : Battle
  /-- 決着の余韻 -/
  state Settling has Timed where
    /-- 最後の様子 -/
    battle : Battle
    /-- 勝ち負け -/
    verdict : Verdict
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
  transition advance (_p : Playing) (o : Outcome) : /-- 戦い続ける -/ Playing | /-- 決着がつく -/ Settling :=
    match o with
    | .ongoing battle => .playing { battle }
    | .settled battle verdict => .settling { battle, verdict, left := 50 }
  transition settle (s : Settling) : /-- 余韻にひたる -/ Settling | /-- 余韻が過ぎる -/ Over :=
    match s.tick with
    | some s => .settling s
    | none => .over { battle := s.battle, verdict := s.verdict }
  /-- 題名へ戻る -/
  transition leave (_o : Over) : Title := {}

def Phase.battle? : Phase → Option Battle
  | .title _ => none
  | .playing p => some p.battle
  | .settling s => some s.battle
  | .over o => some o.battle

/-- 当たった所 -/
structure Blowed where
  /-- 相手の番号 -/
  name : Nat
  /-- 場所 -/
  pos : Vec2
  /-- 威力 -/
  power : Nat

/-- 起きたこと -/
inductive Cue
  | start | grab | slip | kick | flame | hurt | won | lost | repaint
  | tooHeavy (name : Nat)
  | throw (weight : Nat) (gust : Blast)
  | uproot (place : Vec2)
  | thud (places : Array Landing)
  | stomp (places : Array Blast)
  | hit (blows : Array Blowed)
  | wreck (wrecks : Array Wreck)
  | blast (blasts : Array Blast)
  | levelUp (level : Level)
end Game
