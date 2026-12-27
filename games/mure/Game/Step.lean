import Game.Move
import Game.Settle
import Game.Screen
namespace Game
open Igata

variable [Tuning]

/-- 決まる -/
stage judge (toll : @& Toll names) (settled : @& Settled) : Rand Outcome := do
  let b := settled.battle
  if toll.hero.isNone then return .dead b
  if b.hero.xp < b.hero.xpToNext then return .ongoing b
  let hero := { b.hero with xp := b.hero.xp - b.hero.xpToNext, level := b.hero.level.add 1 }
  return .levelUp { b with hero } (← Offers.draw)

/-- 知らせる -/
stage signal (s : @& Scene names) (toll : @& Toll names) (settled : @& Settled) (o : @& Outcome) : Array Cue :=
  let gained := settled.battle.hero.xp > s.hero.xp
  let hurt := toll.hero.any fun h => h.health.now.val < s.hero.health.now.val
  let when (b : Bool) (c : Cue) : Array Cue := if b then #[c] else #[]
  when s.fired .shoot ++ when (s.props.globs.any (·.left.val == 150)) .spit ++ when (s.thunderPath.size > 0) .thunder ++ when s.waveReach.isSome .wave ++ when (s.bursts.size > 0) .burst ++ when (toll.pops.size > 0) .hit ++ when (toll.foes.left.size > 0) .kill ++ when gained .pickup ++ when hurt .hurt
    ++ match o with | .ongoing _ => #[] | .levelUp .. => #[.levelUp] | .dead _ => #[.dead]

/-- 1ステップ -/
flow stepBattle : Input → Battle → Rand (Outcome × Array Cue) :=
  move → strike → suffer → turnOver → judge → signal

def stepPhase (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  match p with
  | .title s => return match s.screen.pressed i with
    | some .start => (.playing s.begin, #[.start])
    | none => (.title s, #[])
  | .playing s =>
    let (o, cues) ← stepBattle i s.battle
    return ((s.advance o).any, cues)
  | .choosing s => return match s.screen.pressed i with
    | some (.act pick) => (.playing (s.choose pick), #[.choose])
    | some (.look desk) => (.choosing (s.ponder desk), #[])
    | none => (.choosing (s.ponder s.desk), #[])
  | .over s => return if i.pressed .confirm || i.pressed .fire then (.title s.retry, #[]) else (.over s, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase } := w
  let ((phase, cues), rng) := stepPhase phase i rng
  ({ rng, phase }, cues)
end Game
