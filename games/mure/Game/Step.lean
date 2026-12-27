import Game.World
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
  return .levelUp { b with hero } (← Offers.draw) (.add 1 (dealSteps.nat - 1))

/-- 知らせる -/
stage signal (s : @& Scene names) (toll : @& Toll names) (settled : @& Settled) (o : @& Outcome) : Array Cue :=
  let gained := settled.battle.hero.xp > s.hero.xp
  let hurt := toll.hero.any fun h => h.health.now.val < s.hero.health.now.val
  let when (b : Bool) (c : Cue) : Array Cue := if b then #[c] else #[]
  let each {α : Type} (xs : Array α) (c : Array α → Cue) : Array Cue := if xs.isEmpty then #[] else #[c xs]
  let menders := s.foes.filterMap fun e => if e.mending s.clock then some e.pos else none
  when s.fired .shoot ++ when (s.props.globs.any (·.left.val == 150)) .spit
    ++ each (s.thunderPath.map fun r => (s.foes.get r).pos) (.thunder <| #[s.hero.pos] ++ ·) ++ s.waveReach.toArray.map (.wave s.hero.pos)
    ++ each s.bursts .burst ++ each menders .mend ++ each toll.blows .hit ++ each toll.foes.left .kill
    ++ when gained .pickup ++ when hurt .hurt
    ++ match o with | .ongoing _ => #[] | .levelUp .. => #[.levelUp] | .dead _ => #[.dead]

/-- 1ステップ -/
flow stepBattle : Action → Battle → Rand (Outcome × Array Cue) :=
  move → strike → suffer → turnOver → judge → signal

def stepPhase (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  match p with
  | .title s => return match s.screen.pressed i with
    | some .start => (.playing s.begin, #[.start])
    | none => (.title s, #[])
  | .playing s =>
    let (o, cues) ← stepBattle i.withoutScreen s.battle
    return ((s.advance o).any, cues)
  | .dealing s => return (s.deal.any, #[])
  | .choosing s => return match s.screen.pressed i with
    | some (.act pick) => (.playing (s.choose pick), #[.choose])
    | some (.look view) => (.choosing (s.regard view), #[])
    | none => (.choosing s, #[])
  | .over s => return match s.screen.pressed i with
    | some .retry => (.title s.retry, #[])
    | none => (.over s, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase, effects } := w
  let ((phase, cues), rng) := stepPhase phase i rng
  ({ rng, effects := effects.next phase cues, phase }, cues)
end Game
