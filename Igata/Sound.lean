import Igata.Basic
namespace Igata

inductive Wave | sine | square | saw | triangle | noise
deriving Repr

abbrev Curve := List (Float × Float)

structure Voice where
  wave : Wave
  pitch : Curve
  volume : Curve
  delay : Float := 0
deriving Repr

abbrev Sound := List Voice

namespace Sound
def slide (w : Wave) (a b dur : Float) (vol : Float := 0.3) : Sound :=
  [{ wave := w, pitch := [(0, a), (dur, b)], volume := [(0, 0), (0.004, vol), (dur, 0)] }]
def tone (w : Wave) (hz dur : Float) (vol : Float := 0.3) : Sound := slide w hz hz dur vol
def held (w : Wave) (hz dur : Float) (vol : Float := 0.3) : Sound :=
  let edge := min 0.02 (dur / 4)
  [{ wave := w, pitch := [(0, hz)], volume := [(0, 0), (edge, vol), (dur - edge, vol * 0.8), (dur, 0)] }]
def later (s : Sound) (sec : Float) : Sound := s.map fun v => { v with delay := v.delay + sec }
def note (n : Float) : Float := 440 * Float.pow 2 ((n - 69) / 12)
def arpeggio (w : Wave) (notes : List Float) (step dur : Float) (vol : Float := 0.25) : Sound :=
  notes.zipIdx.flatMap fun (n, i) => (tone w (note n) dur vol).later (i.fastFloat * step)

private def curve (b : FloatArray) (c : Curve) : FloatArray :=
  c.foldl (fun b (t, v) => (b.push t).push v) (b.push c.length.fastFloat)
def encode (sounds : List Sound) : FloatArray :=
  sounds.foldl (init := .empty) fun b s => s.foldl (init := b) fun b v =>
    let w : Float := match v.wave with | .sine => 0 | .square => 1 | .saw => 2 | .triangle => 3 | .noise => 4
    curve (curve ((b.push w).push v.delay) v.pitch) v.volume
end Sound
end Igata
