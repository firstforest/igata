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
def lightened (s : Sap) (amount : Nat) : Pos := .add 1 (amount * needScale.nat / (100 * (1 + s.hurry)) - 1)
def thirst (s : Sap) : Pos := s.lightened (thirstAt s.depth)
def goal (s : Sap) (extra : Extra) : Pos := s.lightened (extra.base s.depth)
end Sap

/-- スキルがほかのスキルに及ぼす影響 -/
inductive Influence
  /-- 効果を2倍にする -/
  | doubles
  /-- 同じスキルにする -/
  | copied
  /-- 解放条件を軽くする -/
  | hurries
deriving DecidableEq, Repr

def Address.beneath : (source target : Address n) → Option Nat
  | .here, .here => none
  | .here, .under _ rest => some rest.depth
  | .under .left s, .under .left t | .under .right s, .under .right t => s.beneath t
  | .under .., _ => none

def Twig.sapAt (sap : Sap) : Twig n → Address n → Sap
  | .graft .., .here | .bud, _ => sap
  | .graft p l _, .under .left rest => l.sapAt (sap.below p) rest
  | .graft p _ r, .under .right rest => r.sapAt (sap.below p) rest

def Tree.sapAt (t : Tree) (s : Spot) : Sap := (t.get s.limb).sapAt .root s.address

/-- `source` の部品が `target` の部品に及ぼす影響 -/
def Tree.influences (t : Tree) (source target : Spot) : List Influence :=
  if source.limb ≠ target.limb then [] else
    match source.address.beneath target.address, t.at source, t.at target with
    | some between, .grafted giver, .grafted taker =>
      let gives := (t.sapAt source).skill giver
      (if between = 0 && gives = .double then [.doubles] else [])
        ++ (if between = 0 && taker.skill = .mimic then [.copied] else [])
        ++ (if gives = .hurry then [.hurries] else [])
    | _, _, _ => []

/-- 咲くまでに足りない物。条件の付かない部品は、経験値しか待たない -/
inductive Lack : Option Extra → Type
  /-- 経験値だけ -/
  | xp (left : Pos) : Lack need
  /-- 付いた条件だけ -/
  | extra (left : Pos) : Lack (some e)
  /-- 両方 -/
  | both (xp extra : Pos) : Lack (some e)

/-- ランの中の枝。咲いた部品の先だけが解放を待つ -/
inductive Sprig : Nat → Type
  /-- 部品が無い -/
  | bare : Sprig n
  /-- 解放待ち -/
  | waiting (part : Part) (lack : Lack part.need) (beyond : Twig n × Twig n) : Sprig (n + 1)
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

namespace Lack
def fresh (sap : Sap) : (need : Option Extra) → Lack need
  | none => .xp sap.thirst
  | some e => .both sap.thirst (sap.goal e)

def thirsty : Lack need → Bool | .xp _ | .both .. => true | .extra _ => false

def after (e : Extra) (goal left : Pos) (d : Deeds) : Option Pos :=
  match e with
  | .kills => left.sub? d.kills
  | .fruit => left.sub? d.fruits
  | .still => left.sub? (if d.still then 1 else 0)
  | .unhurt => if d.hurt then some goal else left.pred?

/-- 行いの分だけ減る。無くなれば咲く -/
def ease (sap : Sap) (d : Deeds) (sip : Nat) : {need : Option Extra} → Lack need → Option (Lack need)
  | _, .xp left => (left.sub? sip).map .xp
  | some e, .extra left => (after e (sap.goal e) left d).map .extra
  | some e, .both thirst left =>
    match thirst.sub? sip, after e (sap.goal e) left d with
    | some thirst, some left => some (.both thirst left)
    | some thirst, none => some (.xp thirst)
    | none, some left => some (.extra left)
    | none, none => none

def wants (what : Extra) : {need : Option Extra} → Lack need → Bool
  | _, .xp _ => false
  | some e, .extra _ | some e, .both .. => e = what
end Lack

namespace Sprig
def sprout (sap : Sap) : Twig n → Sprig n
  | .tip | .bud => .bare
  | .graft p l r => .waiting p (.fresh sap p.need) (l, r)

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
  | .waiting _ lack _ => if lack.thirsty then 1 else 0
  | .bloomed _ l r => l.thirsty + r.thirsty

def wants (what : Extra) : Sprig n → Bool
  | .bare => false
  | .waiting _ lack _ => lack.wants what
  | .bloomed _ l r => l.wants what || r.wants what

def flowers : Sprig n → Nat
  | .bare | .waiting .. => 0
  | .bloomed _ l r => 1 + l.flowers + r.flowers

def share (gained start turn sharers : Nat) : Nat :=
  let upTo (n : Nat) := (n + sharers - 1 - turn) / sharers
  upTo (start + gained) - upTo start

/-- 行いに応じて育つ。`turn` は、経験値を待つ枝の順番 -/
def grow (d : Deeds) (sip : Nat → Nat) (sap : Sap) (turn : Nat) : Sprig n → Sprig n × Array Bloom
  | .bare => (.bare, #[])
  | .waiting p lack (l, r) =>
    match lack.ease sap d (sip turn) with
    | some lack => (.waiting p lack (l, r), #[])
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
def wants (c : Canopy) (what : Extra) : Bool := c.left.wants what || c.middle.wants what || c.right.wants what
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
