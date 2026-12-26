import Igata.Crowd
import Igata.Traits
/-! 近くにいる個体を素早く探すための格子。毎ステップ作り直して使う。 -/
namespace Igata

/-- 名簿 `names` の群れの、位置の索引。見つかる個体は必ずその名簿にいる。 -/
structure Grid (names : Array Nat) where
  cell : Float
  xs : FloatArray
  ys : FloatArray
  /-- 升ごとの鎖の先頭。0は空、`i+1` は `i` 番目 -/
  head : Array Nat
  next : Array Nat

namespace Grid
variable {names : Array Nat} {α β : Type}

/-- 升の番号。負の座標でも正しく並ぶように、大きくずらしてから切り捨てる。 -/
@[inline] private def coord (cell v : Float) : UInt32 := (v / cell + 1048576.0).toUInt32
/-- 64×64升で繰り返す。隣り合う升どうしは必ず別の番号になる。 -/
@[inline] private def bucket (cx cy : UInt32) : Nat := ((cx &&& 63) + (cy &&& 63) * 64).toNat

/-- `cell` は升の一辺。探す半径の最大と同じくらいにすると速い。 -/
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

@[specialize] private partial def chain [Inhabited β] (g : @& Grid names) (p : Vec2) (r2 : Float) (f : β → Ref names → Vec2 → β) (j : Nat) (acc : β) : β :=
  if h : 0 < j ∧ j - 1 < names.size then
    let i := j - 1
    let q : Vec2 := ⟨g.xs.get! i, g.ys.get! i⟩
    let acc := if Vec2.dist2 p q < r2 then f acc ⟨i, h.2⟩ q else acc
    chain g p r2 f g.next[i]! acc
  else acc

/-- `p` から半径 `r` 以内の個体を順にたたみ込む。順番は毎回同じになる。 -/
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
    else go x0 x1 y1 (cx + 1) cy (chain g p (r * r) f g.head[bucket cx cy]! acc)

/-- 近くの仲間から離れようとする向き。重なりが深いほど強い。`r` は触れ始める距離。
毎ステップ全員が使うので、途中の値を箱に入れずに一続きの繰り返しで書いてある。 -/
partial def crowding (g : @& Grid names) (self : Ref names) (p : Vec2) (r : Float) : Vec2 :=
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
        -- 完全に重なった時は、番号ごとに違う向きへ離れる
        if d2 < 0.0001 then
          let a := self.index.float
          go px py x0 x1 y1 cx cy g.next[i]! (ax + a.cos) (ay + a.sin)
        else
          let l := d2.sqrt; let k := (r - l) / l
          go px py x0 x1 y1 cx cy g.next[i]! (ax + dx * k) (ay + dy * k)
      else go px py x0 x1 y1 cx cy g.next[i]! ax ay
end Grid
end Igata
