import Game.Roll
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def stepPlaying (p : Phase.Playing) (i : Input) : Phase × Array Cue :=
  let heard := p.screen.receive i
  match heard.act, heard.rest.tilt with
  | some .undo, _ => (.playing p.undo, if p.play.past.isEmpty then #[] else #[.undo])
  | some .restart, _ => (.playing p.restart, #[.start])
  | some .leave, _ => (.choosing p.leave, #[.leave])
  | none, some dir => let (turn, cues) := takeTurn dir p.play; ((p.tilt turn).any, cues)
  | none, none => (.playing p, #[])

def fewer (a b : Pos) : Pos := if a.val ≤ b.val then a else b

def stepSettling (s : Phase.Settling) (records : Records Pos) : Phase × Records Pos × Array Cue :=
  match s.settle with
  | .settling s => (.settling s, records, #[])
  | .cleared c => (.cleared c, records.record c.level.level.mark c.moves fewer, #[.cleared])
  | .lost l => (.lost l, records, #[.lost])

def stepPhase (p : Phase) (kept : Kept) (i : Input) : Phase × Records Pos × Array Cue :=
  let unchanged : Phase × Array Cue → Phase × Records Pos × Array Cue := fun (p, cues) => (p, kept.records, cues)
  match p with
  | .choosing c => unchanged <| match (c.screen kept).pressed i with
    | some (.act (.begin level)) => (.playing (c.begin level), #[.start])
    | some (.act .repaint) => (.choosing c, #[.repaint])
    | some (.look focus) => (.choosing (c.regard focus), #[.look])
    | none => (.choosing c, #[])
  | .playing p => unchanged (stepPlaying p i)
  | .settling s => stepSettling s kept.records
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

def repainted (theme : Theme) (cues : Array Cue) : Theme := if cues.any (· matches .repaint) then theme.next else theme

@[export game_init] def init (_seed : UInt32) : World := { phase := .choosing .boot, kept := { records := .blank, theme := .night }, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, records, cues) := stepPhase w.phase w.kept i
  let cues := if (i.withoutScreen : Action).repaint then cues.push .repaint else cues
  ({ phase, kept := { records, theme := repainted w.kept.theme cues }, effects := w.effects.next cues }, cues)
end Game
