import Game.Phase
import Game.Tuning
namespace Game
open Igata

/-- 地面に立っている物 -/
structure Stander (names : Array Nat) has Located where
  /-- 元の体 -/
  body : Ref names
  /-- 種類 -/
  kind : Kind
  /-- いまの重さ -/
  weight : Nat
  /-- 触れた時の威力 -/
  bite : Nat
  /-- 道をふさぐ -/
  gate : Bool

namespace Stander
def radius (s : Stander names) : Float := s.kind.radius
def isFoe (s : Stander names) : Bool := s.kind matches .foe _
def isBarrel (s : Stander names) : Bool := s.kind matches .thing .barrel
def covers (s : Stander names) (place : Vec2) : Bool :=
  let onBody := (place.x - s.pos.x).abs < s.radius && s.pos.y - s.kind.tall < place.y && place.y ≤ s.pos.y
  Vec2.dist s.pos place < s.radius + 8 || onBody
def feels (s : Stander names) : Bool := s.isFoe || s.isBarrel
end Stander

/-- 地面の様子 -/
structure Ground (bodies : Array Nat) where
  /-- 立っている物の名簿 -/
  names : Array Nat
  /-- 立っている物 -/
  standers : Crowd names (Stander bodies)
  /-- 地形 -/
  terrain : Terrain
  /-- 場所で引く表 -/
  grid : Grid names

def widestBody : Float := 42

namespace Ground
def around (g : @& Ground bodies) (reach : Float) (center : Vec2) : Array (Stander bodies) :=
  g.grid.foldNear center (reach + widestBody) #[] fun found r p =>
    let s := g.standers.get r
    if Vec2.dist center p < reach + s.radius then found.push s else found

def nearestBy (standers : Array (Stander bodies)) (center : Vec2) : Option (Stander bodies) :=
  let gap (s : Stander bodies) : Float := Vec2.dist center s.pos - s.radius
  standers.foldl (init := none) fun best s => match best with
    | some b => if gap s < gap b || (gap s == gap b && s.body.isBefore b.body) then some s else some b
    | none => some s
end Ground

def powerOf (weight : Nat) : Nat := 2 ^ (weight + 2)

/-- 壁を引き抜く手 -/
structure Uproot where
  /-- 抜く壁 -/
  wall : Wall
  /-- 離すと投げる操作 -/
  trigger : Trigger
  /-- 引き抜いたレベル -/
  grip : Level
  /-- 重さが足りる -/
  light : Thing.wall.weight ≤ grip.val

/-- 手を動かした後 -/
structure Handled (names : Array Nat) where
  hero : Hero
  bodies : Crowd names (Body names)
  step : Vec2
  aiming : Aiming
  gust : Option Blast := none
  awaiting : Option Pull := none
  uproot : Option Uproot := none
  said : Array Cue

inductive Target (names : Array Nat)
  | body (ref : Ref names)
  | hero

/-- 炎 -/
structure Flame has Located where
  /-- 向き -/
  aim : Vec2

/-- 動いた後の様子 -/
structure Scene (names : Array Nat) where
  /-- 主人公 -/
  hero : Hero
  /-- 体 -/
  bodies : Crowd names (Body names)
  /-- 地面の様子 -/
  ground : Ground names
  /-- 着弾 -/
  landed : Array (Target names × Hit)
  /-- 起きた爆発 -/
  blasts : Array Blast
  /-- 足踏み -/
  stomps : Array Blast
  /-- 投げた風 -/
  gust : Option Blast
  /-- 吐いた炎 -/
  flames : Array Flame
  /-- 落ちた所 -/
  thuds : Array Landing
  /-- 次に起きる爆発 -/
  coming : Array Blast
  /-- 抜け出したか -/
  slipped : Bool
  /-- 蹴ったか -/
  kicked : Bool

structure Blows (names : Array Nat) where
  private mk ::
  bodies : Crowd names Hit
  hero : Hit

@[inline] def Blows.add (b : Blows names) : Target names × Hit → Blows names
  | (.body r, h) => { b with bodies := b.bodies.modify r (·.join h) }
  | (.hero, h) => { b with hero := b.hero.join h }

instance : Gathers (Blows names) (Target names × Hit) where
  blank := ⟨.fill names .none, .none⟩
  add := Blows.add
  anyOrder := by
    rintro ⟨⟨bodies, _⟩, hero⟩ ⟨r | _, h⟩ ⟨r' | _, h'⟩ <;> simp only [Blows.add, Crowd.modify, Hit.join_right_comm]
    congr 2
    apply Array.ext (by simp)
    intro i _ _
    simp only [Array.getElem_modify]
    split <;> split <;> simp [Hit.join_right_comm]

@[always_inline, inline] def hit (target : Target names) (h : Hit) : Emits (Blows names) Unit := emit (target, h)

/-- 居なくなり方 -/
inductive Parting
  /-- 壊れた -/
  | wrecked (wreck : Wreck)
  /-- はぐれた -/
  | strayed

def Parting.wreck? : Parting → Option Wreck | .wrecked w => some w | .strayed => none

structure Toll (names : Array Nat) where
  bodies : Crowd.Sifted names (Body names) Parting
  hero : Option Hero
  blows : Array Blowed

def Toll.wrecks (t : @& Toll names) : Array Wreck := t.bodies.left.filterMap Parting.wreck?

structure Settled where
  battle : Battle
  grown : Array Level
end Game
