import Game.Spray
import Game.Screen
namespace Game
open Igata

variable [Tuning]

/-- 塗る -/
stage soak (r : @& Round) (s : @& Sprayed) (f : @& Flown) : Next :=
  let canvas := (f.landed ++ f.dripped).foldl (fun canvas splat => canvas.paint splat.side splat.center splat.radius) r.canvas
  { round := { clock := r.clock + 1, canvas, painter := s.painter, drops := f.drops } }

/-- 知らせる -/
stage signal (w : @& Walked) (s : @& Sprayed) (f : @& Flown) : Array Cue :=
  let when (b : Bool) (cue : Cue) : Array Cue := if b then #[cue] else #[]
  w.crossing ++ when s.shot.isSome .shoot ++ when s.dry .dry ++ when (!f.landed.isEmpty) (.splat f.landed)

/-- 1ステップ -/
flow stepRound : Action → Round → Rand (Next × Array Cue) :=
  walk → spray → fly → soak → signal

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, round := .on atelier, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let heard := w.round.screen.receive i
  if heard.act matches some .again then ({ rng := w.rng, round := .on atelier, effects := {} }, #[.again])
  else
    let { rng, round, effects } := w
    let ((next, cues), rng) := stepRound heard.rest round rng
    ({ rng, round := next.round, effects := effects.next cues }, cues)
end Game
