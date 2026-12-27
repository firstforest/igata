import Game.Roll
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def stepPlaying (p : Phase.Playing) (i : Input) : Phase × Array Cue :=
  match p.screen.receive i with
  | .act .undo => (.playing p.undo, if p.play.past.isEmpty then #[] else #[.undo])
  | .act .restart => (.playing p.restart, #[.start])
  | .act .leave => (.choosing p.leave, #[.leave])
  | .rest action => match action.tilt with
    | none => (.playing p, #[])
    | some dir => let (turn, cues) := takeTurn dir p.play; ((p.tilt turn).any, cues)

def fewer (a b : Pos) : Pos := if a.val ≤ b.val then a else b

def stepSettling (s : Phase.Settling) (records : Records Pos) : Phase × Records Pos × Array Cue :=
  match s.settle with
  | .settling s => (.settling s, records, #[])
  | .cleared c => (.cleared c, records.record c.level.level.mark c.moves fewer, #[.cleared])
  | .lost l => (.lost l, records, #[.lost])

def stepPhase (p : Phase) (records : Records Pos) (i : Input) : Phase × Records Pos × Array Cue :=
  let unchanged : Phase × Array Cue → Phase × Records Pos × Array Cue := fun (p, cues) => (p, records, cues)
  match p with
  | .choosing c => unchanged <| match (c.screen records).pressed i with
    | some (.act level) => (.playing (c.begin level), #[.start])
    | some (.look focus) => (.choosing (c.regard focus), #[.look])
    | none => (.choosing c, #[])
  | .playing p => unchanged (stepPlaying p i)
  | .settling s => stepSettling s records
  | .cleared c => unchanged <| match c.screen.pressed i with
    | some (.next level) => (.playing (c.begin level), #[.start])
    | some .again => (.playing (c.begin c.level), #[.start])
    | some .leave => (.choosing c.leave, #[.leave])
    | none => (.cleared c, #[])
  | .lost l => unchanged <| match l.screen.pressed i with
    | some .takeBack => (.playing l.takeBack, #[.undo])
    | some .restart => (.playing l.restart, #[.start])
    | some .leave => (.choosing l.leave, #[.leave])
    | none => (.lost l, #[])

@[export game_init] def init (_seed : UInt32) : World := { phase := .choosing .boot, records := .blank, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, records, cues) := stepPhase w.phase w.records i
  ({ phase, records, effects := w.effects.next cues }, cues)
end Game
