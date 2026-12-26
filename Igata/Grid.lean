import Igata.Crowd
import Igata.Traits
namespace Igata

structure Grid (names : Array Nat) where
  cell : Float
  xs : FloatArray
  ys : FloatArray
  -- 0は空、i+1 は i 番目
  head : Array Nat
  next : Array Nat

namespace Grid
variable {names : Array Nat} {α β : Type}

-- 負の座標でも切り捨ての向きをそろえる
@[inline] private def coord (cell v : Float) : UInt32 := (v / cell + 1048576.0).toUInt32
@[inline] private def bucket (cx cy : UInt32) : Nat := ((cx &&& 63) + (cy &&& 63) * 64).toNat

@[specialize] def build [Located α] (cell : Float) (c : @& Crowd names α) : Grid names :=
  let n := names.size
  go 0 (.emptyWithCapacity n) (.emptyWithCapacity n) (Array.replicate 4096 0) (.emptyWithCapacity n)
where
  @[specialize] go (i : Nat) (xs ys : FloatArray) (head next : Array Nat) : Grid names :=
    if h : i < names.size then
      let p := Located.pos (c.get ⟨i, h⟩)
      let b := bucket (coord cell p.x) (coord cell p.y)
      let old := head[b]!
      go (i + 1) (xs.push p.x) (ys.push p.y) (head.set! b (i + 1)) (next.push old)
    else { cell, xs, ys, head, next }
  termination_by names.size - i

@[specialize] private partial def foldBucket [Inhabited β] (g : @& Grid names) (p : Vec2) (r2 : Float) (f : β → Ref names → Vec2 → β) (j : Nat) (acc : β) : β :=
  if h : 0 < j ∧ j - 1 < names.size then
    let i := j - 1
    let q : Vec2 := ⟨g.xs.get! i, g.ys.get! i⟩
    let acc := if Vec2.dist2 p q < r2 then f acc ⟨i, h.2⟩ q else acc
    foldBucket g p r2 f g.next[i]! acc
  else acc

@[specialize] partial def foldNear [Inhabited β] (g : @& Grid names) (p : Vec2) (r : Float) (init : β) (f : β → Ref names → Vec2 → β) : β :=
  let x0 := coord g.cell (p.x - r); let x1 := coord g.cell (p.x + r)
  let y0 := coord g.cell (p.y - r); let y1 := coord g.cell (p.y + r)
  let x1 := if x1 - x0 > 63 then x0 + 63 else x1
  let y1 := if y1 - y0 > 63 then y0 + 63 else y1
  go x0 x1 y1 x0 y0 init
where
  @[specialize] go (x0 x1 y1 cx cy : UInt32) (acc : β) : β :=
    if cy > y1 then acc
    else if cx > x1 then go x0 x1 y1 x0 (cy + 1) acc
    else go x0 x1 y1 (cx + 1) cy (foldBucket g p (r * r) f g.head[bucket cx cy]! acc)

-- 全員が毎ステップ使う。foldNear で書くと小数が箱に入って遅い
partial def awayFromCrowd (g : @& Grid names) (self : Ref names) (p : Vec2) (r : Float) : Vec2 :=
  let x0 := coord g.cell (p.x - r); let x1 := coord g.cell (p.x + r)
  let y0 := coord g.cell (p.y - r); let y1 := coord g.cell (p.y + r)
  go p.x p.y x0 x1 y1 x0 y0 g.head[bucket x0 y0]! 0 0
where
  go (px py : Float) (x0 x1 y1 cx cy : UInt32) (j : Nat) (ax ay : Float) : Vec2 :=
    if j = 0 then
      if cx < x1 then go px py x0 x1 y1 (cx + 1) cy g.head[bucket (cx + 1) cy]! ax ay
      else if cy < y1 then go px py x0 x1 y1 x0 (cy + 1) g.head[bucket x0 (cy + 1)]! ax ay
      else ⟨ax, ay⟩
    else
      let i := j - 1
      let dx := px - g.xs.get! i; let dy := py - g.ys.get! i
      let d2 := dx * dx + dy * dy
      if d2 < r * r && i != self.index then
        if d2 < 0.0001 then
          let ownAngle := self.index.float
          go px py x0 x1 y1 cx cy g.next[i]! (ax + ownAngle.cos) (ay + ownAngle.sin)
        else
          let l := d2.sqrt; let k := (r - l) / l
          go px py x0 x1 y1 cx cy g.next[i]! (ax + dx * k) (ay + dy * k)
      else go px py x0 x1 y1 cx cy g.next[i]! ax ay
end Grid
end Igata
