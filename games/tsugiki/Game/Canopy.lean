import Igata
import Game.Tree
import Game.Tuning
namespace Game
open Igata

variable [Tuning]

/-- 咲いたスキルの合計 -/
structure Arsenal where
  /-- 弾の数 -/
  shot : Nat := 1
  /-- 威力 -/
  power : Nat := 0
  /-- 連射 -/
  haste : Nat := 0
  /-- 貫通 -/
  pierce : Nat := 0
  /-- 刃 -/
  blade : Nat := 0
  /-- 雷 -/
  thunder : Nat := 0
  /-- 波 -/
  wave : Nat := 0
  /-- 爆発 -/
  burst : Nat := 0
  /-- 体力 -/
  vigor : Nat := 0
  /-- 実り -/
  harvest : Nat := 0

def Arsenal.gain (a : Arsenal) (times : Nat) : Skill → Arsenal
  | .shot => { a with shot := a.shot + times }
  | .power => { a with power := a.power + times }
  | .haste => { a with haste := a.haste + times }
  | .pierce => { a with pierce := a.pierce + times }
  | .blade => { a with blade := a.blade + times }
  | .thunder => { a with thunder := a.thunder + times }
  | .wave => { a with wave := a.wave + times }
  | .burst => { a with burst := a.burst + times }
  | .vigor => { a with vigor := a.vigor + times }
  | .harvest => { a with harvest := a.harvest + times }
  | .double | .mimic | .hurry => a

/-- 上の枝から流れてくる物 -/
structure Sap where
  /-- 根からの段 -/
  depth : Nat
  /-- 効果の倍率 -/
  times : Nat
  /-- 促しの重なり -/
  hurry : Nat
  /-- すぐ上のスキル -/
  above : Skill

namespace Sap
def root : Sap := { depth := 0, times := 1, hurry := 0, above := .shot }
def skill (s : Sap) (p : Part) : Skill := match p.skill with | .mimic => s.above | other => other
def below (s : Sap) (p : Part) : Sap :=
  let skill := s.skill p
  { depth := s.depth + 1, above := skill
    times := if skill = .double then 2 * s.times else 1
    hurry := if skill = .hurry then s.hurry + s.times else s.hurry }
def goal (s : Sap) (need : Need) : Pos := .add 1 (need.base s.depth * needScale.nat / (100 * (1 + s.hurry)) - 1)
end Sap

/-- ランの中の枝。咲いた部品の先だけが解放を待つ -/
inductive Sprig : Nat → Type
  /-- 部品が無い -/
  | bare : Sprig n
  /-- 解放待ち -/
  | waiting (part : Part) (left : Pos) (beyond : Twig n × Twig n) : Sprig (n + 1)
  /-- 咲いた -/
  | bloomed (part : Part) (left right : Sprig n) : Sprig (n + 1)

/-- 1ステップの行い -/
structure Deeds where
  /-- 得た経験値 -/
  xp : Nat := 0
  /-- 倒した数 -/
  kills : Nat := 0
  /-- 拾った木の実 -/
  fruits : Nat := 0
  /-- 傷ついたか -/
  hurt : Bool := false
  /-- 立ち止まっているか -/
  still : Bool := false

/-- 花 -/
structure Bloom where
  /-- 咲いたスキル -/
  skill : Skill
  /-- 効果の倍率 -/
  times : Nat

namespace Sprig
def sprout (sap : Sap) : Twig n → Sprig n
  | .tip | .bud => .bare
  | .graft p l r => .waiting p (sap.goal p.need) (l, r)

def full : Twig n → Sprig n
  | .tip | .bud => .bare
  | .graft p l r => .bloomed p (full l) (full r)

def total (sap : Sap) (a : Arsenal) : Sprig n → Arsenal
  | .bare | .waiting .. => a
  | .bloomed p l r =>
    let below := sap.below p
    r.total below (l.total below (a.gain sap.times (sap.skill p)))

def thirsty : Sprig n → Nat
  | .bare => 0
  | .waiting p .. => if p.need = .xp then 1 else 0
  | .bloomed _ l r => l.thirsty + r.thirsty

def flowers : Sprig n → Nat
  | .bare | .waiting .. => 0
  | .bloomed _ l r => 1 + l.flowers + r.flowers

def share (gained start turn sharers : Nat) : Nat :=
  let upTo (n : Nat) := (n + sharers - 1 - turn) / sharers
  upTo (start + gained) - upTo start

def remaining (need : Need) (goal left : Pos) (d : Deeds) (sip : Nat) : Option Pos :=
  match need with
  | .xp => left.sub? sip
  | .kills => left.sub? d.kills
  | .fruit => left.sub? d.fruits
  | .still => left.sub? (if d.still then 1 else 0)
  | .unhurt => if d.hurt then some goal else left.pred?

/-- 行いに応じて育つ。`turn` は、経験値を待つ枝の順番 -/
def grow (d : Deeds) (sip : Nat → Nat) (sap : Sap) (turn : Nat) : Sprig n → Sprig n × Array Bloom
  | .bare => (.bare, #[])
  | .waiting p left (l, r) =>
    match remaining p.need (sap.goal p.need) left d (sip turn) with
    | some left => (.waiting p left (l, r), #[])
    | none => (.bloomed p (sprout (sap.below p) l) (sprout (sap.below p) r), #[{ skill := sap.skill p, times := sap.times }])
  | .bloomed p l r =>
    let below := sap.below p
    let (l', first) := l.grow d sip below turn
    let (r', second) := r.grow d sip below (turn + l.thirsty)
    (.bloomed p l' r', first ++ second)
end Sprig

/-- ランの中の木 -/
structure Canopy where
  /-- 左の枝 -/
  left : Sprig height
  /-- 中の枝 -/
  middle : Sprig height
  /-- 右の枝 -/
  right : Sprig height
  /-- これまでに配った経験値 -/
  poured : Nat

namespace Canopy
def sprout (t : Tree) : Canopy :=
  { left := .sprout .root t.left, middle := .sprout .root t.middle, right := .sprout .root t.right, poured := 0 }
def full (t : Tree) : Canopy := { left := .full t.left, middle := .full t.middle, right := .full t.right, poured := 0 }
def arsenal (c : Canopy) : Arsenal := c.right.total .root (c.middle.total .root (c.left.total .root {}))
def flowers (c : Canopy) : Nat := c.left.flowers + c.middle.flowers + c.right.flowers

/-- 行いに応じて育つ -/
def grow (c : Canopy) (d : Deeds) : Canopy × Array Bloom :=
  let sharers := c.left.thirsty + c.middle.thirsty + c.right.thirsty
  let sip (turn : Nat) : Nat := Sprig.share d.xp c.poured turn sharers
  let (left, a) := c.left.grow d sip .root 0
  let (middle, b) := c.middle.grow d sip .root c.left.thirsty
  let (right, c') := c.right.grow d sip .root (c.left.thirsty + c.middle.thirsty)
  ({ left, middle, right, poured := c.poured + d.xp }, a ++ b ++ c')
end Canopy
end Game
