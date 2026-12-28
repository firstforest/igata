import Igata
import Game.Traits
import Game.Part
namespace Game
open Igata

/-- 敵の種類 -/
inductive Body
  /-- ザコ -/
  | grunt
  /-- すばしこい -/
  | swift
  /-- 大きい -/
  | brute
deriving DecidableEq

namespace Body
def radius : Body → Float | .grunt => 11 | .swift => 10 | .brute => 24
def speed : Body → Float | .grunt => 1.0 | .swift => 1.7 | .brute => 0.65
def stamina : Body → Nat | .grunt => 6 | .swift => 4 | .brute => 60
def worth : Body → Pos | .grunt => 1 | .swift => 1 | .brute => 8
end Body

/-- 敵 -/
machine Enemy where
  /-- 生存 -/
  state Alive has Located, Living, Pushable where
    /-- 種類 -/
    body : Body
    /-- 運んでいる部品 -/
    cargo : Option Part
  /-- 倒れた -/
  state Fallen has Located where
    /-- 倒れた種類 -/
    was : Body
    /-- 落とす部品 -/
    cargo : Option Part
  /-- 現れる -/
  entry spawn (pos : Vec2) (body : Body) (hp : Pos) : Alive := { pos, body, cargo := none, health := .full hp, drift := .zero }
  /-- 部品を運んで現れる -/
  entry carry (pos : Vec2) (part : Part) (hp : Pos) : Alive := { pos, body := .brute, cargo := some part, health := .full hp, drift := .zero }
  transition suffer (e : Alive) (hit : Hit) : /-- 耐える -/ Alive | /-- 倒れる -/ Fallen :=
    match withstand e hit with
    | none => .fallen { pos := e.pos, was := e.body, cargo := e.cargo }
    | some e => .alive e
end Game
