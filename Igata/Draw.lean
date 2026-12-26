import Igata.Basic
/-! 絵をコードで書くための部品。画面は横960×縦540の単位で、左上が原点。

`Draw Unit` は描く命令の列を作る計算。命令は数の配列に積まれ、画面側がまとめてGPUへ送る。
後に描いた物が手前に来る。 -/
namespace Igata

/-- 赤緑青と不透明度。`0x5eead4` のように書ける。 -/
structure Color where
  rgb : UInt32
  alpha : Float := 1
deriving Repr, Inhabited
instance : OfNat Color n := ⟨{ rgb := UInt32.ofNat n }⟩
/-- 不透明度を変える。0で見えなくなる。 -/
@[inline] def Color.fade (c : Color) (a : Float) : Color := { c with alpha := c.alpha * a }
/-- 2色を混ぜる。`t` が1で `b` になる。 -/
def Color.mix (a b : Color) (t : Float) : Color :=
  let part (s : UInt32) : UInt32 :=
    let x := ((a.rgb >>> s) &&& 255).toFloat; let y := ((b.rgb >>> s) &&& 255).toFloat
    (x + (y - x) * t).toUInt32 <<< s
  { rgb := part 16 ||| part 8 ||| part 0, alpha := a.alpha + (b.alpha - a.alpha) * t }

abbrev Draw := StateM FloatArray

namespace Draw
def screenW : Float := 960
def screenH : Float := 540
/-- 画面の中央 -/
def center : Vec2 := ⟨480, 270⟩

/-- 命令1つは10個の数。種類、位置、半分の大きさ、回転、角丸、線の太さ、色、不透明度。 -/
@[inline] private def put (kind x y w h rot round line : Float) (c : Color) : Draw Unit := modify fun b =>
  ((((((((((b.push kind).push x).push y).push w).push h).push rot).push round).push line).push c.rgb.toFloat).push c.alpha)

/-- 画面全体を塗る。 -/
def clear (c : Color) : Draw Unit := put 4 0 0 0 0 0 0 0 c
/-- これ以降の座標を、`at_` が画面中央に来る見え方にする。 -/
def camera (at_ : Vec2) (zoom : Float := 1) : Draw Unit := put 3 at_.x at_.y zoom 0 0 0 0 0
/-- 画面座標に戻す。点数などの表示に使う。 -/
def screen : Draw Unit := camera center
/-- `line` が0なら塗りつぶし、正なら輪郭線の太さ。 -/
def circle (p : Vec2) (r : Float) (c : Color) (line : Float := 0) : Draw Unit := put 0 p.x p.y r r 0 r line c
/-- 中心と大きさで置く四角。 -/
def box (p size : Vec2) (c : Color) (round : Float := 0) (rot : Float := 0) (line : Float := 0) : Draw Unit :=
  put 0 p.x p.y (size.x / 2) (size.y / 2) rot round line c
/-- 左上と大きさで置く四角。 -/
def rect (p size : Vec2) (c : Color) (round : Float := 0) : Draw Unit := box (p + size * (0.5 : Float)) size c round
/-- 正多角形。3なら三角形。角の1つが `rot` の向きを指す。 -/
def polygon (sides : Nat) (p : Vec2) (r : Float) (c : Color) (rot : Float := 0) (line : Float := 0) : Draw Unit :=
  put 1 p.x p.y r r rot sides.float line c
/-- 端の丸い線分。 -/
def segment (a b : Vec2) (width : Float) (c : Color) : Draw Unit :=
  let d := b - a
  box (Vec2.mix a b 0.5) ⟨d.len + width, width⟩ c (width / 2) d.angle

inductive Align | left | center | right
/-- 文字。`p` は文字の高さの中央。日本語も使える。 -/
def text (s : String) (p : Vec2) (size : Float) (c : Color) (align : Align := .center) : Draw Unit := do
  let n := s.length
  put 2 p.x p.y size n.float (match align with | .left => 0 | .center => 1 | .right => 2) 0 0 c
  modify fun b => s.foldl (fun b ch => b.push ch.val.toFloat) b
  modify fun b => ((n + 9) / 10 * 10 - n).fold (fun _ _ b => b.push 0) b

/-- 命令列を取り出す。 -/
def render (d : Draw Unit) : FloatArray := (d (.emptyWithCapacity 4096)).2
end Draw
end Igata
