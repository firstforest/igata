import Game.Move
import Game.Settle
import Game.Screen
namespace Game
open Igata

/-- 決まる -/
def judge (toll : @& Toll names) (b : Battle) : Rand Outcome := do
  if toll.hero.isNone then return .dead b
  if b.hero.xp < b.hero.xpToNext then return .ongoing b
  let hero := { b.hero with xp := b.hero.xp - b.hero.xpToNext, level := b.hero.level.add 1 }
  return .levelUp { b with hero } (← Offers.draw)

def cuesOf (s : @& Scene names) (toll : @& Toll names) (gained : Bool) (o : @& Outcome) : Array Cue :=
  let hurt := toll.hero.any fun h => h.health.now.val < s.hero.health.now.val
  let when (b : Bool) (c : Cue) : Array Cue := if b then #[c] else #[]
  when s.fired .shoot ++ when (s.props.globs.any (·.left.val == 150)) .spit ++ when ((thunderPath s).size > 0) .thunder ++ when (waveReach s).isSome .wave ++ when (s.bursts.size > 0) .burst ++ when (toll.pops.size > 0) .hit ++ when (toll.foes.left.size > 0) .kill ++ when gained .pickup ++ when hurt .hurt
    ++ match o with | .ongoing _ => #[] | .levelUp .. => #[.levelUp] | .dead _ => #[.dead]

/-- 1ステップ -/
def stepBattle (t : Tuning) (b : Battle) (i : Input) : Rand (Outcome × Array Cue) := do
  let scene := move t i b
  let blows := strike scene
  let toll := suffer scene blows
  let next ← turnOver t scene toll
  let gained := next.hero.xp > scene.hero.xp
  let outcome ← judge toll next
  return (outcome, cuesOf scene toll gained outcome)

def stepPhase (t : Tuning) (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  match p with
  | .title s => return match s.screen.pressed i with
    | some .start => (.playing s.begin, #[.start])
    | none => (.title s, #[])
  | .playing s =>
    let (o, cues) ← stepBattle t s.battle i
    return ((s.advance o).any, cues)
  | .choosing s => return match s.screen.pressed i with
    | some pick => (.playing (s.choose pick), #[.choose])
    | none => (.choosing s, #[])
  | .over s => return if i.pressed .confirm || i.pressed .fire then (.title s.retry, #[]) else (.over s, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot }

@[export game_step] def step (t : Tuning) (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase } := w
  let ((phase, cues), rng) := stepPhase t phase i rng
  ({ rng, phase }, cues)
end Game
