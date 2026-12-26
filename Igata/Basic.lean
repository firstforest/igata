/-! 値の部品。範囲の決まった数、2次元ベクトル、乱数、入力。 -/
/-- 小数にする。標準の `Nat.toFloat` は大きな数のために遅いので、毎ステップの計算ではこちらを使う。 -/
@[inline] def Nat.float (n : Nat) : Float := n.toUInt32.toFloat

namespace Igata

/-- 正の数。0は作れない。 -/
abbrev Pos := { n : Nat // 0 < n }

namespace Pos
/-- `d` だけ減らす。0以下になるなら `none` で、呼び手は必ず尽きた場合を書く。 -/
@[inline] def sub? (p : Pos) (d : Nat) : Option Pos :=
  if h : d < p.val then some ⟨p.val - d, by omega⟩ else none
/-- 1つ減らす。残り時間を進めるのに使う。 -/
@[inline] def pred? (p : Pos) : Option Pos := p.sub? 1
@[inline] def add (p : Pos) (d : Nat) : Pos := ⟨p.val + d, Nat.lt_of_lt_of_le p.property (Nat.le_add_right ..)⟩
/-- 上限 `cap` を超えない範囲で増やす。 -/
@[inline] def heal (p : Pos) (d : Nat) (cap : Pos) : Pos :=
  ⟨min (p.val + d) cap.val, by have := p.property; have := cap.property; omega⟩
end Pos
instance : Inhabited Pos := ⟨⟨1, by decide⟩⟩
instance {n : Nat} : OfNat Pos (n + 1) := ⟨⟨n + 1, Nat.succ_pos n⟩⟩

structure Vec2 where
  x : Float
  y : Float
deriving Repr, Inhabited, BEq

namespace Vec2
@[inline] def zero : Vec2 := ⟨0, 0⟩
@[inline] protected def add (a b : Vec2) : Vec2 := ⟨a.x + b.x, a.y + b.y⟩
@[inline] protected def sub (a b : Vec2) : Vec2 := ⟨a.x - b.x, a.y - b.y⟩
@[inline] def scale (a : Vec2) (k : Float) : Vec2 := ⟨a.x * k, a.y * k⟩
instance : Add Vec2 := ⟨Vec2.add⟩
instance : Sub Vec2 := ⟨Vec2.sub⟩
instance : HMul Vec2 Float Vec2 := ⟨Vec2.scale⟩
@[inline] def len2 (a : Vec2) : Float := a.x * a.x + a.y * a.y
@[inline] def len (a : Vec2) : Float := a.len2.sqrt
@[inline] def dist2 (a b : Vec2) : Float := let x := a.x - b.x; let y := a.y - b.y; x * x + y * y
@[inline] def dist (a b : Vec2) : Float := (dist2 a b).sqrt
/-- 長さ1の向き。長さ0なら0のまま。 -/
@[inline] def unit (a : Vec2) : Vec2 := let l := a.len; if l > 0.000001 then ⟨a.x / l, a.y / l⟩ else zero
/-- 角度(ラジアン)の向き。 -/
@[inline] def polar (r angle : Float) : Vec2 := ⟨r * angle.cos, r * angle.sin⟩
@[inline] def angle (a : Vec2) : Float := Float.atan2 a.y a.x
/-- 目標へ、最大 `step` だけ近づく。 -/
@[inline] def toward (a goal : Vec2) (step : Float) : Vec2 :=
  let d := dist a goal; if d ≤ step then goal else a + (goal - a) * (step / d)
@[inline] def mix (a b : Vec2) (t : Float) : Vec2 := ⟨a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t⟩
end Vec2

/-- 乱数の状態。ゲームの状態に入れて持ち回るので、同じ種なら同じ列になる。 -/
structure Rng where
  state : UInt32
deriving Repr, Inhabited

/-- 乱数を使う計算。使うことが型に出る。 -/
abbrev Rand := StateM Rng

namespace Rand
def bits : Rand UInt32 := modifyGet fun ⟨s⟩ =>
  let s := s + 0x6D2B79F5
  let t := (s ^^^ (s >>> 15)) * (s ||| 1)
  let t := t ^^^ (t + (t ^^^ (t >>> 7)) * (t ||| 61))
  (t ^^^ (t >>> 14), ⟨s⟩)
/-- 0以上1未満。 -/
def unit : Rand Float := do return (← bits).toFloat / 4294967296.0
def range (lo hi : Float) : Rand Float := do return lo + (hi - lo) * (← unit)
/-- 0以上 `n` 未満。 -/
def below (n : Nat) (h : 0 < n := by decide) : Rand (Fin n) := do return ⟨(← bits).toNat % n, Nat.mod_lt _ h⟩
/-- 確率 `p` で真。 -/
def chance (p : Float) : Rand Bool := do return (← unit) < p
end Rand

inductive Button
  | left | right | up | down | fire | confirm | one | two | three
deriving Repr, BEq

/-- 1ステップ分の入力。記録と再生の単位でもある。 -/
structure Input where
  /-- 押されているボタンのビット列 -/
  held : UInt32
  /-- このステップで押し始めたボタンのビット列 -/
  fresh : UInt32
  /-- 画面座標でのポインタの位置 -/
  pointer : Vec2
deriving Repr, Inhabited

@[export igata_input] private def Input.make (held fresh : UInt32) (x y : Float) : Input := { held, fresh, pointer := ⟨x, y⟩ }

namespace Button
def mask : Button → UInt32
  | .left => 1 | .right => 2 | .up => 4 | .down => 8 | .fire => 16
  | .confirm => 32 | .one => 64 | .two => 128 | .three => 256
end Button

namespace Input
def isDown (i : Input) (b : Button) : Bool := i.held &&& b.mask != 0
def pressed (i : Input) (b : Button) : Bool := i.fresh &&& b.mask != 0
/-- 上下左右から作った、長さ1以下の向き。 -/
def direction (i : Input) : Vec2 :=
  let axis (neg pos : Button) : Float := (if i.isDown pos then 1 else 0) - (if i.isDown neg then 1 else 0)
  Vec2.unit ⟨axis .left .right, axis .up .down⟩
end Input
end Igata
