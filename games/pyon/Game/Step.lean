import Game.Meet
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def stepPhase (p : Phase) (album : Album) (i : Input) : Phase × Album × Array Cue :=
  match p with
  | .choosing c => match (c.screen album).pressed i with
    | some (.act course) => (.playing (c.begin course), album, #[.start])
    | some (.look focus) => (.choosing (c.regard focus), album, if focus = c.focus then #[] else #[.look])
    | none => (.choosing c, album, #[])
  | .playing p => match p.screen.receive i with
    | .act .leave => (.choosing p.leave, album, #[.leave])
    | .rest action => let (outcome, cues) := stepTrip action p.trip; ((p.advance outcome).any, album, cues)
  | .fainted f => match f.revive with
    | .fainted f => (.fainted f, album, #[])
    | .playing p => (.playing p, album, #[.revive])
  | .arrived a => match a.settle with
    | .arrived a => (.arrived a, album, #[])
    | .cleared c => (.cleared c, album.record c.course c.score, #[])
  | .cleared c => match c.screen.pressed i with
    | some (.begin course) => (.playing (c.begin course), album, #[.start])
    | some .leave => (.choosing c.leave, album, #[.leave])
    | none => (.cleared c, album, #[])

@[export game_init] def init (_seed : UInt32) : World := { phase := .choosing .boot, album := .blank, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, album, cues) := stepPhase w.phase w.album i
  ({ phase, album, effects := w.effects.next phase cues }, cues)
end Game
