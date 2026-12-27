import Igata
import Game.Tuning
import Game.Enemy
import Game.Hero
namespace Game
open Igata

/-- 弾の飛び方 -/
inductive Aim (names : Array Nat)
  /-- 敵を追う -/
  | homing (target : Ref names)
  /-- まっすぐ飛ぶ -/
  | stray

/-- 弾 -/
structure Shot (names : Array Nat) has Located, Timed where
  /-- 向き -/
  dir : Vec2
  /-- 飛び方 -/
  aim : Aim names
  /-- 当たった時の一撃 -/
  hit : Hit

/-- 貫く槍 -/
structure Spear (names : Array Nat) has Located, Timed where
  /-- 向き -/
  dir : Vec2
  /-- もう貫いた敵 -/
  struck : Array (Ref names)

/-- 点いた爆弾 -/
structure Fuse has Located, Timed

/-- 毒の玉 -/
structure Glob has Located, Timed where
  /-- 向き -/
  dir : Vec2

/-- 毒の沼 -/
structure Pool has Located, Timed

def poolRadius : Float := 48
def burstRadius : Float := 80
def mendRadius : Float := 110

/-- 経験値の石 -/
structure Gem has Located where
  /-- 経験値 -/
  worth : Pos

/-- 場の物 -/
structure Props (names : Array Nat) where
  /-- 弾 -/
  shots : Array (Shot names) := #[]
  /-- 毒の玉 -/
  globs : Array Glob := #[]
  /-- 毒の沼 -/
  pools : Array Pool := #[]
  /-- 貫く槍 -/
  spears : Array (Spear names) := #[]
  /-- 点いた爆弾 -/
  fuses : Array Fuse := #[]
  /-- 経験値の石 -/
  gems : Array Gem := #[]

/-- 戦い -/
structure Battle where
  /-- 経過ステップ -/
  clock : Nat
  /-- 主人公 -/
  hero : Hero
  /-- 名簿 -/
  names : Array Nat
  /-- 生きている敵 -/
  foes : Crowd names Enemy.Alive
  /-- 場の物 -/
  props : Props names
  /-- 次の通し番号 -/
  nextName : Nat
  /-- 次に撃つまで -/
  cooldown : Nat
  /-- 倒した数 -/
  kills : Nat

def Battle.fresh : Battle :=
  { clock := 0, hero := .fresh, names := #[], foes := .empty, props := {}, nextName := 1, cooldown := 30, kills := 0 }

/-- 1ステップ戦った結果 -/
inductive Outcome
  | ongoing (battle : Battle)
  | levelUp (battle : Battle) (offers : Offers)
  | dead (battle : Battle)

/-- 説明の開き方 -/
inductive Fold
  /-- 閉じている -/
  | closed
  /-- 開いている -/
  | opened
deriving BEq, Nonempty

/-- 強化画面の見方 -/
structure Desk where
  /-- 選択中 -/
  focus : Pick
  /-- 説明 -/
  detail : Fold

def Desk.fresh : Desk := { focus := .a, detail := .closed }

/-- 場面 -/
machine Phase where
  /-- 題名 -/
  state Title
  /-- 戦闘中 -/
  state Playing where
    /-- 戦い -/
    battle : Battle
  /-- 強化を選ぶ -/
  state Choosing where
    /-- 止まっている戦い -/
    battle : Battle
    /-- 選択肢 -/
    offers : Offers
    /-- 見方 -/
    desk : Desk
  /-- 負け -/
  state Over where
    /-- 最後の様子 -/
    battle : Battle
  /-- 起動 -/
  entry boot : Title := {}
  /-- はじめる -/
  transition begin (_t : Title) : Playing := { battle := .fresh }
  /-- 1ステップ戦う -/
  transition advance (_p : Playing) (o : Outcome) : Playing | Choosing | Over :=
    match o with
    | .ongoing battle => .playing { battle }
    | .levelUp battle offers => .choosing { battle, offers, desk := .fresh }
    | .dead battle => .over { battle }
  /-- 見方を変える -/
  transition regard (c : Choosing) (desk : Desk) : Choosing := { c with desk }
  /-- 強化を選んだ -/
  transition choose (c : Choosing) (pick : Pick) : Playing :=
    { battle := { c.battle with hero := c.battle.hero.improve (c.offers.get pick) } }
  /-- もう一度 -/
  transition retry (_o : Over) : Title := {}

def Phase.clock? : Phase → Option Nat
  | .title _ => none
  | .playing p => some p.battle.clock
  | .choosing c => some c.battle.clock
  | .over o => some o.battle.clock

structure Blow where
  foe : Nat
  pos : Vec2
  power : Nat

/-- 起きたこと -/
inductive Cue
  | start | shoot | spit | pickup | hurt | levelUp | choose | dead
  | hit (blows : Array Blow)
  | kill (fallen : Array Enemy.Fallen)
  | thunder (path : Array Vec2)
  | wave (center : Vec2) (reach : Float)
  | burst (centers : Array Vec2)
  | mend (centers : Array Vec2)
end Game
