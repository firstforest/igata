import Game.Roll
import Game.Screen
namespace Game
open Igata

variable [Tuning]

def swiped (v : Vec2) : Option Dir :=
  if v.len < swipeLength.val then none
  else if v.x.abs > v.y.abs then some (if v.x < 0 then .left else .right)
  else some (if v.y < 0 then .up else .down)

def Finger.sense (f : Finger) (i : Input) : Finger × Option Dir :=
  let down := i.isDown .click
  let lifted : Finger := .up .release
  match f with
  | .up u => (if i.pressed .click then .down (u.touch i.pointer) else .up u, none)
  | .down d => match swiped (i.pointer - d.start) with
    | some dir => (if down then .swept d.sweep else lifted, some dir)
    | none => (if down then .down d else lifted, none)
  | .swept s => (if down then .swept s else lifted, none)

def arrow (i : Input) : Option Dir :=
  if i.isDown .click then none else (Listed.all : Array Dir).find? (i.pressed ·.key)

def stepPlaying (p : Phase.Playing) (i : Input) : Phase × Array Cue :=
  match p.screen.pressed i with
  | some .undo => (.playing p.undo, if p.play.past.isEmpty then #[] else #[.undo])
  | some .restart => (.playing p.restart, #[.start])
  | some .leave => (.choosing p.leave, #[.leave])
  | none =>
    let (finger, dir) := p.finger.sense i
    let p := p.feel finger
    match dir <|> arrow i with
    | none => (.playing p, #[])
    | some dir => let (turn, cues) := takeTurn dir p.play; ((p.tilt turn).any, cues)

def stepSettling (s : Phase.Settling) (progress : Progress) : Phase × Progress × Array Cue :=
  match s.settle with
  | .settling s => (.settling s, progress, #[])
  | .cleared c => (.cleared c, progress.record c.level c.moves, #[.cleared])
  | .lost l => (.lost l, progress, #[.lost])

def stepPhase (p : Phase) (progress : Progress) (i : Input) : Phase × Progress × Array Cue :=
  let unchanged : Phase × Array Cue → Phase × Progress × Array Cue := fun (p, cues) => (p, progress, cues)
  match p with
  | .choosing c => unchanged <| match (c.screen progress).pressed i with
    | some (.act level) => (.playing (c.begin level), #[.start])
    | some (.look focus) => (.choosing (c.regard focus), #[.look])
    | none => (.choosing c, #[])
  | .playing p => unchanged (stepPlaying p i)
  | .settling s => stepSettling s progress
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

@[export game_init] def init (_seed : UInt32) : World := { phase := .choosing .boot, progress := .none, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, progress, cues) := stepPhase w.phase w.progress i
  ({ phase, progress, effects := w.effects.next cues }, cues)
end Game
