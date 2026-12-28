import Game.Way
namespace Game
open Igata

/-- 体力 -/
structure Health where
  /-- いまの体力 -/
  now : Pos
  /-- 上限 -/
  max : Pos
  /-- 上限を超えない -/
  le : now.val ≤ max.val

namespace Health
def full (max : Pos) : Health := ⟨max, max, Nat.le_refl _⟩
def endure (h : Health) (pain : Nat) : Option Health :=
  if lt : pain < h.now.val then some ⟨⟨h.now.val - pain, by omega⟩, h.max, by have := h.le; simp; omega⟩ else none
def share (h : Health) : Float := h.now.val.fastFloat / h.max.val.fastFloat
end Health

/-- 体力を持つ -/
trait Living where
  /-- 体力 -/
  health : Health
  /-- 傷を受ける -/
  action endure (s : Self) (pain : Nat) : Option Self := (s.health.endure pain).map fun health => { health }

/-- 攻めの間を持つ -/
trait Striking where
  /-- 次に攻められるまで -/
  reload : Option Pos
  /-- 攻められるか -/
  action ready (s : Self) : Bool := s.reload.isNone
  /-- 間を1ステップ進める -/
  action recover (s : Self) : Self := { reload := s.reload.bind (·.pred?) }
  /-- 攻めて間を空ける -/
  action spend (_s : Self) (rest : Pos) : Self := { reload := some rest }

/-- 進み方 -/
inductive Manner
  /-- 戦いながら -/
  | fighting
  /-- 急いで -/
  | hurrying
deriving DecidableEq

/-- 働き手の仕事 -/
machine Job where
  /-- 手すき -/
  state Idle
  /-- 歩く -/
  state Walking where
    /-- 道 -/
    way : Way
    /-- 着いたとみなす近さ -/
    room : Float
  /-- 鉱石へ向かう -/
  state Heading where
    /-- 鉱石 -/
    ore : OreId
  /-- 掘る -/
  state Digging has Timed where
    /-- 鉱石 -/
    ore : OreId
  /-- 運ぶ -/
  state Hauling where
    /-- 鉱石 -/
    ore : OreId
    /-- 荷 -/
    load : Pos
  /-- 働き始める -/
  entry begin (ore : OreId) : Heading := { ore }
  /-- 命じられて歩く -/
  transition walk (_j : Job) (way : Way) (room : Float) : Walking := { way, room }
  /-- 命じられて掘りに行く -/
  transition mine (_j : Job) (ore : OreId) : Heading := { ore }
  /-- 着いた -/
  transition arrive (_w : Walking) : Idle := {}
  /-- 着いた -/
  transition arrive (h : Heading) (steps : Pos) : Digging := { ore := h.ore, left := steps }
  transition dig (d : Digging) (load : Pos) : /-- 掘り進める -/ Digging | /-- 掘り終わる -/ Hauling :=
    match d.tick with
    | some d => .digging d
    | none => .hauling { ore := d.ore, load }
  /-- 納めた -/
  transition deliver (h : Hauling) : Heading drops load := { ore := h.ore }

/-- 兵の務め -/
machine Duty (foes : Array Nat) where
  /-- 守る -/
  state Guard
  /-- 進む -/
  state March where
    /-- 道 -/
    way : Way
    /-- 着いたとみなす近さ -/
    room : Float
    /-- 進み方 -/
    manner : Manner
  /-- 追う -/
  state Chase where
    /-- 狙う敵 -/
    target : Ref foes, lost => Guard
  /-- 立つ -/
  entry stand : Guard := {}
  /-- 命じられて進む -/
  transition order (_d : Duty) (way : Way) (room : Float) (manner : Manner) : March := { way, room, manner }
  /-- 着いた -/
  transition arrive (_m : March) : Guard := {}
  /-- 命じられて追う -/
  transition pursue (_d : Duty) (target : Ref foes) : Chase := { target }

/-- 兵種 -/
inductive Arms
  /-- 剣 -/
  | sword
  /-- 弓 -/
  | bow
deriving DecidableEq

/-- 兵 -/
structure Soldier (foes : Array Nat) has Striking where
  /-- 兵種 -/
  arms : Arms
  /-- 務め -/
  duty : Duty foes

/-- 作れる駒 -/
inductive Kind
  /-- 働き手 -/
  | worker
  /-- 兵 -/
  | soldier (arms : Arms)
deriving DecidableEq

/-- 駒の役 -/
inductive Role (foes : Array Nat)
  /-- 働き手 -/
  | worker (job : Job)
  /-- 兵 -/
  | soldier (soldier : Soldier foes)

/-- 駒 -/
structure Troop (foes : Array Nat) has Located, Living where
  /-- 役 -/
  role : Role foes

/-- 倒れた駒 -/
structure Fallen has Located where
  /-- 種類 -/
  was : Kind
  /-- 陣営 -/
  side : Side

namespace Kind
def label : Kind → String | .worker => "働き手" | .soldier .sword => "剣兵" | .soldier .bow => "弓兵"
def price : Kind → Nat | .worker => 50 | .soldier .sword => 60 | .soldier .bow => 75
def toil : Kind → Pos | .worker => 240 | .soldier .sword => 220 | .soldier .bow => 260
def health : Kind → Pos | .worker => 20 | .soldier .sword => 44 | .soldier .bow => 26
def pace : Kind → Float | .worker => 1.25 | .soldier .sword => 1.15 | .soldier .bow => 1.05
end Kind

namespace Arms
def reach : Arms → Float | .sword => 25 | .bow => 135
def sight : Arms → Float | .sword => 150 | .bow => 180
def power : Arms → Nat | .sword => 6 | .bow => 5
def rest : Arms → Pos | .sword => 40 | .bow => 55
end Arms

namespace Troop
def raised (kind : Kind) (pos : Vec2) (firstOre : OreId) : Troop foes :=
  { pos, health := .full kind.health, role := match kind with
    | .worker => .worker (.heading (.begin firstOre))
    | .soldier arms => .soldier { arms, duty := .guard .stand, reload := none } }
def kind (u : Troop foes) : Kind := match u.role with | .worker _ => .worker | .soldier s => .soldier s.arms
def isSoldier (u : Troop foes) : Bool := u.role matches .soldier _
def quarry (u : Troop foes) : Option (Ref foes) :=
  match u.role with
  | .soldier { duty := .chase c, .. } => some c.target
  | _ => none
def follow (foes : @& Crowd.Remap old new) (u : Troop old) : Troop new :=
  { u with role := match u.role with
    | .worker job => .worker job
    | .soldier s => .soldier { s with duty := s.duty.follow foes } }
end Troop
end Game
