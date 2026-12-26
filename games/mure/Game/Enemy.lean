import Igata
import Game.Traits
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

/-- 毒吐きの行動 -/
machine Spit where
  /-- 間合い取り -/
  state Prowl where
    /-- 次に吐けるまで -/
    calm : Nat
  /-- ふくらみ -/
  state Swell has Timed where
    /-- 狙う向き -/
    aim : Vec2
  /-- 現れる -/
  entry hatch : Prowl := { calm := 90 }
  /-- 間合いを取る -/
  transition wait (p : Prowl) : Prowl := { calm := p.calm - 1 }
  /-- 狙いを定める -/
  transition target (_p : Prowl) (aim : Vec2) : Swell := { left := 30, aim }
  /-- 吐く -/
  transition spew (s : Swell) : Swell | Prowl :=
    match s.tick with
    | some s => .swell s
    | none => .prowl { calm := 120 }

/-- 敵の種類 -/
inductive Body
  /-- ザコ -/
  | grunt
  /-- すばしこい -/
  | swift
  /-- 突進型 -/
  | brute (act : Act)
  /-- 毒吐き -/
  | spitter (spit : Spit)
  /-- 癒し手 -/
  | mender
  /-- 爆弾 -/
  | bomb

/-- 敵 -/
machine Enemy where
  /-- 生存 -/
  state Alive has Located, Living, Poisonable, Freezable, Burnable, Pushable where
    /-- 種類 -/
    body : Body
    /-- 被弾の光 -/
    flash : Nat
  /-- 死亡演出 -/
  state Dying has Located where
    /-- 倒れた種類 -/
    was : Body
    /-- 倒れてから -/
    age : Fin 16
  /-- 現れる -/
  entry spawn (pos : Vec2) (body : Body) (hp : Pos) : Alive :=
    { pos, body, health := .full hp, poison := none, frost := none, burn := none, drift := .zero, flash := 0 }
  /-- 考える -/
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
    | .spitter spit =>
      let spit : Spit := match spit with
        | .prowl p => if p.calm = 0 && Vec2.dist e.pos hero < 300 then .swell (p.target (hero - e.pos).unit) else .prowl p.wait
        | .swell s => s.spew.any
      { e with body := .spitter spit }
    | _ => e
  /-- 傷と毒を受ける -/
  transition suffer (e : Alive) (hit : Hit) (clock : Nat) : Alive | Dying :=
    match withstand e hit clock with
    | none => .dying { pos := e.pos, was := e.body, age := 0 }
    | some e => .alive { e with flash := if hit.power > 0 then 5 else e.flash - 1 }
  /-- 消えていく -/
  transition fade (d : Dying) : Dying | gone :=
    match d.age.next? with
    | some age => .dying { d with age }
    | none => .gone

def Enemy.Alive.spewing (e : Enemy.Alive) : Option Vec2 :=
  match e.body with
  | .spitter (.swell s) => if s.left.val = 1 && !e.frozen then some s.aim else none
  | _ => none
end Game
