import Igata.Basic
/-! 音をコードで書くための部品。波形と、高さ・大きさの変化を組み合わせる。 -/
namespace Igata

inductive Wave | sine | square | saw | triangle | noise
deriving Repr

/-- 時刻(秒)と値の折れ線。 -/
abbrev Curve := List (Float × Float)

/-- 1つの波形。 -/
structure Voice where
  wave : Wave
  /-- 高さ(Hz)の変化。`noise` では、残す音の高さの上限になる -/
  pitch : Curve
  /-- 大きさ(0〜1)の変化。最後の時刻で鳴り終わる -/
  volume : Curve
  /-- 鳴り始めるまでの秒数 -/
  delay : Float := 0
deriving Repr

/-- 同時に鳴らす波形の集まり。 -/
abbrev Sound := List Voice

namespace Sound
/-- すぐ立ち上がって消えていく音。`a` から `b` へ高さが滑る。 -/
def slide (w : Wave) (a b dur : Float) (vol : Float := 0.3) : Sound :=
  [{ wave := w, pitch := [(0, a), (dur, b)], volume := [(0, 0), (0.004, vol), (dur, 0)] }]
def tone (w : Wave) (hz dur : Float) (vol : Float := 0.3) : Sound := slide w hz hz dur vol
/-- 遅らせる。 -/
def later (s : Sound) (sec : Float) : Sound := s.map fun v => { v with delay := v.delay + sec }
/-- 音名の番号から高さへ。69がラ(440Hz)、1で半音。 -/
def note (n : Float) : Float := 440 * Float.pow 2 ((n - 69) / 12)
/-- 順に鳴らす。 -/
def arpeggio (w : Wave) (notes : List Float) (step dur : Float) (vol : Float := 0.25) : Sound :=
  notes.zipIdx.flatMap fun (n, i) => (tone w (note n) dur vol).later (i.float * step)

private def curve (b : FloatArray) (c : Curve) : FloatArray :=
  c.foldl (fun b (t, v) => (b.push t).push v) (b.push c.length.float)
/-- 画面側へ渡す数の列にする。 -/
def encode (sounds : List Sound) : FloatArray :=
  sounds.foldl (init := .empty) fun b s => s.foldl (init := b) fun b v =>
    let w : Float := match v.wave with | .sine => 0 | .square => 1 | .saw => 2 | .triangle => 3 | .noise => 4
    curve (curve ((b.push w).push v.delay) v.pitch) v.volume
end Sound
end Igata
