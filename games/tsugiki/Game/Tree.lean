import Igata
import Game.Part
namespace Game
open Igata

/-- 枝。あと何段のばせるかを型に持ち、親の無い部品は書けない -/
inductive Twig : Nat → Type
  /-- 行き止まり -/
  | tip : Twig 0
  /-- 芽 -/
  | bud : Twig (n + 1)
  /-- 継いだ部品 -/
  | graft (part : Part) (left right : Twig n) : Twig (n + 1)

/-- 左右 -/
inductive Side
  /-- 左 -/
  | left
  /-- 右 -/
  | right
deriving DecidableEq

/-- 枝の中の場所 -/
inductive Address : Nat → Type
  /-- ここ -/
  | here : Address (n + 1)
  /-- 枝の先 -/
  | under (side : Side) (rest : Address n) : Address (n + 1)
deriving DecidableEq

/-- 場所にある物 -/
inductive Slot
  /-- 枝が届いていない -/
  | absent
  /-- 芽 -/
  | bud
  /-- 部品 -/
  | grafted (part : Part)

namespace Address
def depth : Address n → Nat
  | .here => 0
  | .under _ rest => rest.depth + 1

def row : (n depth : Nat) → List (Address n)
  | 0, _ => []
  | _ + 1, 0 => [.here]
  | n + 1, d + 1 => (row n d).map (.under .left) ++ (row n d).map (.under .right)
end Address

namespace Twig
def blank : {n : Nat} → Twig n
  | 0 => .tip
  | _ + 1 => .bud

def parts : Twig n → List Part
  | .tip | .bud => []
  | .graft p l r => p :: (l.parts ++ r.parts)

def «at» : Twig n → Address n → Slot
  | .bud, .here => .bud
  | .bud, .under .. => .absent
  | .graft p _ _, .here => .grafted p
  | .graft _ l _, .under .left rest => l.at rest
  | .graft _ _ r, .under .right rest => r.at rest

/-- 継ぐ。前からあった部品は返す -/
def plant : Twig n → Address n → Part → Option (Twig n × Option Part)
  | .bud, .here, new => some (.graft new blank blank, none)
  | .bud, .under .., _ => none
  | .graft old l r, .here, new => some (.graft new l r, some old)
  | .graft p l r, .under .left rest, new => (l.plant rest new).map fun (l, old) => (.graft p l r, old)
  | .graft p l r, .under .right rest, new => (r.plant rest new).map fun (r, old) => (.graft p l r, old)

/-- 先の枝ごと抜く -/
def uproot : Twig n → Address n → Twig n × List Part
  | t@(.graft ..), .here => (.bud, t.parts)
  | .bud, _ => (.bud, [])
  | .graft p l r, .under .left rest => let (l, out) := l.uproot rest; (.graft p l r, out)
  | .graft p l r, .under .right rest => let (r, out) := r.uproot rest; (.graft p l r, out)

private def write : Twig n → List String
  | .tip => []
  | .bud => ["-"]
  | .graft p l r => "+" :: (Savable.write p ++ l.write ++ r.write)

private def read : (n : Nat) → List String → Option (Twig n × List String)
  | 0, words => some (.tip, words)
  | n + 1, words => match words with
    | "-" :: words => some (.bud, words)
    | "+" :: words => do
      let (p, words) ← Savable.read (α := Part) words
      let (l, words) ← read n words
      let (r, words) ← read n words
      return (.graft p l r, words)
    | _ => none

instance : Savable (Twig n) where
  shape := s!"Twig{n}{Savable.shape Part}"
  write := write
  read := read n
end Twig

/-- 太い枝 -/
inductive Limb
  /-- 左 -/
  | left
  /-- 中 -/
  | middle
  /-- 右 -/
  | right
deriving DecidableEq

instance : Listed Limb where
  all := #[.left, .middle, .right]
  complete a := by cases a <;> simp

abbrev height : Nat := 4

/-- 木の中の場所 -/
structure Spot where
  /-- 太い枝 -/
  limb : Limb
  /-- 枝の中の場所 -/
  address : Address height
deriving DecidableEq

def Spot.row (depth : Nat) : List Spot :=
  (Listed.all : Array Limb).toList.flatMap fun limb => (Address.row height depth).map fun address => { limb, address }

/-- 木 -/
structure Tree where
  /-- 左の枝 -/
  left : Twig height
  /-- 中の枝 -/
  middle : Twig height
  /-- 右の枝 -/
  right : Twig height
deriving Savable

namespace Tree
def get (t : Tree) : Limb → Twig height | .left => t.left | .middle => t.middle | .right => t.right
def set (t : Tree) (limb : Limb) (twig : Twig height) : Tree :=
  match limb with | .left => { t with left := twig } | .middle => { t with middle := twig } | .right => { t with right := twig }
def parts (t : Tree) : List Part := t.left.parts ++ t.middle.parts ++ t.right.parts
def «at» (t : Tree) (s : Spot) : Slot := (t.get s.limb).at s.address
def plant (t : Tree) (s : Spot) (p : Part) : Option (Tree × Option Part) :=
  ((t.get s.limb).plant s.address p).map fun (twig, old) => (t.set s.limb twig, old)
def uproot (t : Tree) (s : Spot) : Tree × List Part :=
  let (twig, out) := (t.get s.limb).uproot s.address
  (t.set s.limb twig, out)
end Tree

/-- 同じ部品をまとめて、効果の順に並べる -/
def pilesOf (parts : List Part) : List (Part × Nat) :=
  (parts.eraseDups.mergeSort fun a b => a.place ≤ b.place).map fun p => (p, parts.count p)

/-- 庭。木と、まだ継いでいない部品 -/
structure Garden where
  /-- 木 -/
  tree : Tree
  /-- 手持ちの部品 -/
  bag : List Part
deriving Savable

namespace Garden
def fresh : Garden := {
  tree := {
    left := .graft ⟨.power, none⟩ .bud .bud
    middle := .graft ⟨.shot, none⟩ (.graft ⟨.haste, none⟩ .bud .bud) .bud
    right := .bud }
  bag := [⟨.blade, none⟩, ⟨.double, none⟩, ⟨.power, some .unhurt⟩, ⟨.vigor, none⟩, ⟨.pierce, none⟩] }

def parts (g : Garden) : List Part := g.tree.parts ++ g.bag

/-- 部品を継ぐ。入れ替わった部品は手持ちに戻る -/
def plant (g : Garden) (s : Spot) (p : Part) : Option (Garden × Option Part) :=
  if p ∈ g.bag then
    (g.tree.plant s p).map fun (tree, old) => ({ tree, bag := old.toList ++ g.bag.erase p }, old)
  else none

/-- 部品を先の枝ごと抜く -/
def uproot (g : Garden) (s : Spot) : Garden :=
  let (tree, out) := g.tree.uproot s
  { tree, bag := out ++ g.bag }

def gather (g : Garden) (found : Array Part) : Garden := { g with bag := found.toList ++ g.bag }

def piles (g : Garden) : List (Part × Nat) := pilesOf g.bag
end Garden
end Game
