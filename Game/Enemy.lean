import Igata
import Game.Traits
/-! 敵の規則。このファイルを読めば、敵に起こりうることがすべて分かる。 -/
namespace Game
open Igata

/-- 突進型の行動 -/
machine Act where
  /-- 追跡 -/
  state Approach where
    /-- 次に構えられるまで -/
    calm : Nat
  /-- 構え -/
  state Windup has Timed where
    /-- 狙う向き -/
    aim : Vec2
  /-- 突進 -/
  state Dash has Timed where
    /-- 向き -/
    dir : Vec2
  /-- 息切れ -/
  state Rest has Timed
  /-- 動き始める -/
  entry start : Approach := { calm := 60 }
  /-- 間合いを計る -/
  transition wait (a : Approach) : Approach := { calm := a.calm - 1 }
  /-- 間合いに入った -/
  transition notice (_a : Approach) (aim : Vec2) : Windup := { left := 36, aim }
  /-- 力をためる -/
  transition charge (w : Windup) : Windup | Dash :=
    match w.tick with
    | some w => .windup w
    | none => .dash { left := 26, dir := w.aim }
  /-- 走り抜ける -/
  transition run (d : Dash) : Dash | Rest :=
    match d.tick with
    | some d => .dash d
    | none => .rest { left := 50 }
  /-- 息を整える -/
  transition recover (r : Rest) : Rest | Approach :=
    match r.tick with
    | some r => .rest r
    | none => .approach { calm := 40 }

/-- 敵の種類。突進の行動を持つのは突進型だけ。 -/
inductive Body
  /-- ザコ -/
  | grunt
  /-- すばしこい -/
  | swift
  /-- 突進型 -/
  | brute (act : Act)

/-- 敵 -/
machine Enemy where
  /-- 生存 -/
  state Alive has Located, Poisonable, Freezable where
    /-- 種類 -/
    body : Body
    /-- 体力 -/
    hp : Pos
    /-- 被弾の光 -/
    flash : Nat
  /-- 死亡演出 -/
  state Dying has Located, Timed where
    /-- 大きかったか -/
    big : Bool
  /-- 現れる -/
  entry spawn (pos : Vec2) (body : Body) (hp : Pos) : Alive :=
    { pos, body, hp, poison := none, frost := none, flash := 0 }
  /-- 突進型が考える -/
  transition think (e : Alive) (hero : Vec2) : Alive :=
    if e.frozen then e else
    match e.body with
    | .brute act =>
      let act : Act := match act with
        | .approach a =>
          if a.calm = 0 && Vec2.dist e.pos hero < 230 then .windup (a.notice (hero - e.pos).unit) else .approach a.wait
        | .windup w => w.charge.any
        | .dash d => d.run.any
        | .rest r => r.recover.any
      { e with body := .brute act }
    | _ => e
  /-- 傷と毒を受ける -/
  transition suffer (e : Alive) (hit : Hit) (clock : Nat) : Alive | Dying :=
    match e.hp.sub? (pain e hit clock) with
    | none => .dying { pos := e.pos, left := 16, big := match e.body with | .brute _ => true | _ => false }
    | some hp => .alive { afflict e hit with hp, flash := if hit.power > 0 then 5 else e.flash - 1 }
  /-- 消えていく -/
  transition fade (d : Dying) : Dying | gone :=
    match d.tick with
    | some d => .dying d
    | none => .gone
end Game
