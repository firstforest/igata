import Game.Meet
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def stepPhase (p : Phase) (records : Records Best) (i : Input) : Phase × Records Best × Array Cue :=
  match p with
  | .choosing c => match (c.screen records).pressed i with
    | some (.act course) => (.playing (c.begin course), records, #[.start])
    | some (.look focus) => (.choosing (c.regard focus), records, if focus = c.focus then #[] else #[.look])
    | none => (.choosing c, records, #[])
  | .playing p =>
    let heard := p.screen.receive i
    match heard.act with
    | some .leave => (.choosing p.leave, records, #[.leave])
    | none => let (outcome, cues) := stepTrip heard.rest p.trip; ((p.advance outcome).any, records, cues)
  | .fainted f => match f.revive with
    | .fainted f => (.fainted f, records, #[])
    | .playing p => (.playing p, records, #[.revive])
  | .arrived a => match a.settle with
    | .arrived a => (.arrived a, records, #[])
    | .cleared c => (.cleared c, records.record c.course.course.mark { steps := c.score.steps, drops := c.score.drops } Best.both, #[])
  | .cleared c => match c.screen.pressed i with
    | some (.begin course) => (.playing (c.begin course), records, #[.start])
    | some .leave => (.choosing c.leave, records, #[.leave])
    | none => (.cleared c, records, #[])

@[export game_init] def init (_seed : UInt32) : World := { phase := .choosing .boot, records := .blank, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, records, cues) := stepPhase w.phase w.records i
  ({ phase, records, effects := w.effects.next phase cues }, cues)
end Game
