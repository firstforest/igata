import Game.Spray
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def homeSize : Float := 60

/-- 塗る -/
stage soak (r : @& Round) (d : @& Decided) (w : @& Walked) (f : @& Flown) (s : @& Smeared) : Next :=
  let homes : Array Splat := w.returned.map fun side => { side, center := (atelier.startOf side).center, radius := homeSize }
  { round := { clock := r.clock + 1, canvas := (r.canvas.soak (f.landed ++ f.dripped)).soak (s.bursts ++ homes), painters := s.painters, trigger := d.trigger, rival := d.rival, drops := f.drops } }

/-- 知らせる -/
stage signal (action : Action) (w : @& Walked) (s : @& Sprayed) (f : @& Flown) (m : @& Smeared) : Array Cue :=
  let when (b : Bool) (cue : Cue) : Array Cue := if b then #[cue] else #[]
  w.crossing ++ s.shots.map (.shoot ·.side) ++ when (s.dry && action.spray matches some (.began _)) .dry ++ when (!f.landed.isEmpty) (.splat f.landed)
    ++ (#[Side.mine, .theirs].filter fun side => f.hits.get side > 0).map .smeared ++ m.popped.map (fun p => .burst p.side p.place) ++ w.returned.map .returned

/-- 1ステップ -/
flow stepRound : Action → Round → Rand (Next × Array Cue) :=
  decide → walk → spray → fly → suffer → soak → signal

def roundSteps : Pos := ⟨seconds.nat * 60 + 1, Nat.succ_pos _⟩
def hurrySteps : Nat := 600

def stepPhase (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  match p with
  | .title t => return match t.screen.pressed i with
    | some .start => (.playing (t.begin (.on atelier) roundSteps), #[.start])
    | none => (.title t, #[])
  | .playing p =>
    let heard := p.screen.receive i
    if heard.act matches some .again then return (.playing (p.begin (.on atelier) roundSteps), #[.start])
    let (next, cues) ← stepRound heard.rest p.round
    return match p.advance next.round with
      | .playing p => (.playing p, if p.left.val ≤ hurrySteps ∧ p.left.val % 60 = 0 then cues.push .hurry else cues)
      | .closing c => (.closing c, cues.push .closed)
  | .closing c => return match c.settle with
    | .closing c => (.closing c, #[])
    | .over o => (.over o, #[.result o.round.canvas.tally.verdict])
  | .over o => return match o.screen.pressed i with
    | some .start => (.playing (o.begin (.on atelier) roundSteps), #[.start])
    | none => (.over o, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase, effects } := w
  let ((phase, cues), rng) := stepPhase phase i rng
  ({ rng, phase, effects := if cues.any (· matches .start) then {} else effects.next cues }, cues)
end Game
