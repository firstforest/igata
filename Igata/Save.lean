import Igata.Basic
namespace Igata

class Savable (α : Type) where
  shape : String
  write : α → List String
  read : List String → Option (α × List String)

namespace Savable
variable {α β : Type}

def shapeOfField [Savable β] (_ : α → β) : String := shape β

def save [Savable α] (a : α) : String := " ".intercalate (shape α :: write a)
def load [Savable α] (text : String) : Option α := do
  let written :: words := text.splitOn " " | none
  guard (written = shape α)
  let (a, []) ← read words | none
  return a

instance : Savable Nat where
  shape := "Nat"
  write n := [toString n]
  read
    | word :: words => word.toNat?.map (·, words)
    | [] => none

instance {holds : α → Prop} [Savable α] [DecidablePred holds] : Savable { a // holds a } where
  shape := shape α
  write a := write a.val
  read words := do
    let (a, words) ← read words
    if h : holds a then some (⟨a, h⟩, words) else none

instance [Savable α] [Savable β] : Savable (α × β) where
  shape := s!"({shape α},{shape β})"
  write := fun (a, b) => write a ++ write b
  read words := do
    let (a, words) ← read words
    let (b, words) ← read words
    return ((a, b), words)

private def readMany [Savable α] : Nat → List String → Option (List α × List String)
  | 0, words => some ([], words)
  | n + 1, words => do
    let (a, words) ← read words
    let (rest, words) ← readMany n words
    return (a :: rest, words)

instance [Savable α] : Savable (List α) where
  shape := s!"[{shape α}]"
  write all := toString all.length :: all.flatMap write
  read words := do
    let (n, words) ← read (α := Nat) words
    guard (n ≤ words.length)
    readMany n words
end Savable

def Savable.ofNames [Listed α] (shape : String) (name : α → String) (whenGone : α) : Savable α where
  shape
  write a := [name a]
  read
    | word :: words => some (((Listed.all : Array α).find? (name · = word)).getD whenGone, words)
    | [] => none

structure Mark where
  private mk ::
  private value : UInt64
deriving Repr, DecidableEq

def Mark.of (lines : List String) : Mark :=
  let mix (h : UInt64) (code : UInt32) : UInt64 := (h ^^^ code.toUInt64) * 0x100000001b3
  ⟨lines.foldl (init := 0xcbf29ce484222325) fun h line => mix (line.foldl (fun h c => mix h c.val) h) 10⟩

instance : Savable Mark where
  shape := "Mark"
  write m := Savable.write m.value.toNat
  read words := (Savable.read (α := Nat) words).map fun (n, words) => (⟨.ofNat n⟩, words)

structure Records (α : Type) where
  private mk ::
  private entries : List (Mark × α)
deriving Repr

namespace Records
variable {α : Type}

def blank : Records α := ⟨[]⟩
def of? (r : Records α) (mark : Mark) : Option α := (r.entries.find? (·.1 = mark)).map (·.2)
private def put (r : Records α) (mark : Mark) (a : α) : Records α := ⟨(mark, a) :: r.entries.filter (·.1 ≠ mark)⟩
def record (r : Records α) (mark : Mark) (new : α) (better : (old new : α) → α) : Records α :=
  r.put mark (match r.of? mark with | some old => better old new | none => new)

instance [Savable α] : Savable (Records α) where
  shape := s!"Records{Savable.shape (List (Mark × α))}"
  write r := Savable.write r.entries
  read words := (Savable.read (α := List (Mark × α)) words).map fun (all, words) => (all.foldr (fun (mark, a) r => r.put mark a) blank, words)
end Records
end Igata
