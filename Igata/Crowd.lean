import Igata.Basic
/-! 名簿つきの群れ。

`Crowd names α` は、名簿 `names` に載っている個体の列。`Ref names` は、その名簿にいる誰か1体への参照。
参照の型に名簿が入っているので、個体が減って名簿が変わると、古い参照は型が合わなくなる。
付け替え(`follow`)を通すまでコンパイルが通らず、「消えた敵を狙う弾」は書けない。

証明は実行時に消える。`Crowd` はただの配列、`Ref` はただの番号になる。 -/
namespace Igata

/-- 名簿にいる誰か1体への参照。 -/
structure Ref (names : Array Nat) where
  index : Nat
  isLt : index < names.size

instance : Repr (Ref names) := ⟨fun r _ => "→" ++ repr (names[r.index]'r.isLt)⟩

/-- 参照が指す個体の名前(通し番号)。 -/
@[inline] def Ref.name (r : Ref names) : Nat := names[r.index]'r.isLt

/-- 名簿 `names` と同じ並びの列。 -/
structure Crowd (names : Array Nat) (α : Type) where
  items : Array α
  same : items.size = names.size

namespace Crowd
variable {names : Array Nat} {α β γ : Type}

instance [Repr α] : Repr (Crowd names α) := ⟨fun c _ => repr (names.zip c.items)⟩
instance [Inhabited α] : Inhabited (Crowd names α) := ⟨⟨Array.replicate names.size default, by simp⟩⟩

def empty : Crowd #[] α := ⟨#[], rfl⟩
@[inline] def size (c : @& Crowd names α) : Nat := c.items.size
@[inline] def get (c : @& Crowd names α) (r : Ref names) : α := c.items[r.index]'(c.same.symm ▸ r.isLt)
@[inline] def set (c : Crowd names α) (r : Ref names) (a : α) : Crowd names α :=
  ⟨c.items.set r.index a (c.same.symm ▸ r.isLt), by simp [c.same]⟩
@[inline] def modify (c : Crowd names α) (r : Ref names) (f : α → α) : Crowd names α :=
  ⟨c.items.modify r.index f, by simp [c.same]⟩
/-- 全員に同じ値を割り当てる。 -/
@[inline] def fill (names : @& Array Nat) (a : α) : Crowd names α := ⟨Array.replicate names.size a, by simp⟩
@[inline] def map (c : Crowd names α) (f : α → β) : Crowd names β := ⟨c.items.map f, by simp [c.same]⟩
/-- 参照つきで全員を作り直す。 -/
@[inline] def mapRef (c : Crowd names α) (f : Ref names → α → β) : Crowd names β :=
  ⟨c.items.mapFinIdx fun i a h => f ⟨i, c.same ▸ h⟩ a, by simp [c.same]⟩
@[inline] def ref? (names : @& Array Nat) (i : Nat) : Option (Ref names) := if h : i < names.size then some ⟨i, h⟩ else none

/-- 詰め直した後の番号 `r` が元の `i` 番目と同じ個体を指す。0 は「もういない」。 -/
def Follows (old new : Array Nat) (i r : Nat) : Prop := r = 0 ∨ (0 < r ∧ new[r - 1]? = old[i]?)

theorem Follows.push {old new : Array Nat} {i r : Nat} (h : Follows old new i r) (hi : i < old.size) (v : Nat) :
    Follows old (new.push v) i r := by
  rcases h with h | ⟨h0, h⟩
  · exact .inl h
  · refine .inr ⟨h0, ?_⟩
    have : r - 1 < new.size := by
      rw [Array.getElem?_eq_getElem hi] at h
      exact (Array.getElem?_eq_some_iff.mp h).1
    rw [Array.getElem?_push_lt this, ← h, Array.getElem?_eq_getElem this]

/-- 名簿の付け替え表。生き残った個体は、必ず同じ名前の個体へ移る。 -/
structure Remap (old new : Array Nat) where
  table : Array Nat
  size : table.size = old.size
  ok : ∀ i (h : i < table.size), Follows old new i table[i]

/-- 古い参照を新しい名簿へ移す。もういなければ `none`。同じ名前を指すことが型に出る。 -/
@[inline] def Remap.follow {old new : Array Nat} (m : @& Remap old new) (r : Ref old) : Option { r' : Ref new // r'.name = r.name } :=
  let k := m.table[r.index]'(m.size.symm ▸ r.isLt)
  if h : k = 0 then none else
    have e2 := ((m.ok r.index (m.size.symm ▸ r.isLt)).resolve_left h).2
    have hk : k - 1 < new.size := by
      rw [Array.getElem?_eq_getElem r.isLt] at e2; exact (Array.getElem?_eq_some_iff.mp e2).1
    some ⟨⟨k - 1, hk⟩, by
      rw [Array.getElem?_eq_getElem r.isLt, Array.getElem?_eq_getElem hk] at e2
      simpa [Ref.name] using e2⟩

/-- 1体の行き先。群れに残るか、別の状態になって出ていくか。 -/
inductive Fate (α β : Type)
  | stay (a : α)
  | leave (b : β)

structure Sifting (old : Array Nat) (α β : Type) (i : Nat) where
  names : Array Nat
  kept : Crowd names α
  left : Array β
  table : Array Nat
  size : table.size = i
  ok : ∀ j (h : j < table.size), Follows old names j table[j]

/-- 振り分けの結果。残った群れ、出ていった者、参照の付け替え表。 -/
structure Sifted (old : Array Nat) (α β : Type) where
  names : Array Nat
  kept : Crowd names α
  left : Array β
  remap : Remap old names

@[specialize] def sift.go {old : Array Nat} (c : @& Crowd old α) (f : Ref old → α → Fate β γ) (i : Nat)
    (s : Sifting old β γ i) (hi : i ≤ old.size) : Sifting old β γ old.size :=
  if h : i < old.size then
    let v := old[i]
    match f ⟨i, h⟩ (c.get ⟨i, h⟩) with
    | .stay a =>
      let { names, kept := ⟨items, same⟩, left, table, size, ok } := s
      go c f (i + 1) {
        names := names.push v, kept := ⟨items.push a, by simp [same]⟩, left
        table := table.push (names.push v).size
        size := by simp [size]
        ok := by
          intro j hj
          rw [Array.getElem_push]
          split
          · next hlt => exact (ok j hlt).push (by omega) _
          · next hge =>
            have : j = i := by simp at hj; omega
            subst this
            exact .inr ⟨by simp, by simp [h, v]⟩ } h
    | .leave b =>
      let { names, kept, left, table, size, ok } := s
      go c f (i + 1) {
        names, kept, left := left.push b, table := table.push 0
        size := by simp [size]
        ok := by
          intro j hj
          rw [Array.getElem_push]
          split
          · next hlt => exact ok j hlt
          · exact .inl rfl } h
  else (show i = old.size by omega) ▸ s
termination_by old.size - i

/-- 1体ずつ行き先を決めて振り分ける。 -/
@[inline] def sift {old : Array Nat} (c : @& Crowd old α) (f : Ref old → α → Fate β γ) : Sifted old β γ :=
  let s := sift.go c f 0 {
    names := Array.emptyWithCapacity (old.size + 8), kept := ⟨Array.emptyWithCapacity (old.size + 8), by simp⟩, left := #[]
    table := Array.emptyWithCapacity old.size, size := by simp, ok := by intro j h; simp at h } (Nat.zero_le _)
  { names := s.names, kept := s.kept, left := s.left, remap := ⟨s.table, s.size, s.ok⟩ }

/-- 新入りを1体加える。いまいる個体の付け替え表も新しい名簿向けになる。 -/
@[inline] def Sifted.join {old : Array Nat} (s : Sifted old α γ) (name : Nat) (a : α) : Sifted old α γ :=
  let { names, kept := ⟨items, same⟩, left, remap := ⟨table, size, ok⟩ } := s
  { names := names.push name, kept := ⟨items.push a, by simp [same]⟩, left
    remap := ⟨table, size, fun i h => (ok i h).push (size ▸ h) _⟩ }

/-- 条件に最も合う(値が最小の)1体を選ぶ。 -/
@[specialize] def minBy? (c : @& Crowd names α) (cost : α → Option Float) : Option (Ref names) :=
  go 0 none 0
where
  @[specialize] go (i : Nat) (best : Option (Ref names)) (b : Float) : Option (Ref names) :=
    if h : i < names.size then
      match cost (c.get ⟨i, h⟩) with
      | none => go (i + 1) best b
      | some v => if best.isNone || v < b then go (i + 1) (some ⟨i, h⟩) v else go (i + 1) best b
    else best
  termination_by names.size - i
end Crowd
end Igata
