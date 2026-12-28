import Game.World
import Game.Move
import Game.Settle
import Game.Screen
namespace Game
open Igata

variable [Tuning]

/-- 決まる -/
stage judge (toll : @& Toll names) (settled : @& Settled) : Outcome :=
  if toll.hero.isNone then .dead settled.battle else .ongoing settled.battle

/-- 知らせる -/
stage signal (s : @& Scene names) (toll : @& Toll names) (gleaned : @& Gleaned) (growth : @& Growth) (o : @& Outcome) : Array Cue :=
  let when (b : Bool) (c : Cue) : Array Cue := if b then #[c] else #[]
  let each {α : Type} (xs : Array α) (c : Array α → Cue) : Array Cue := if xs.isEmpty then #[] else #[c xs]
  let { deeds, found, .. } := gleaned
  when s.fired .shoot
    ++ each (s.thunderPath.map fun r => (s.foes.get r).pos) (.thunder <| #[s.hero.pos] ++ ·) ++ s.waveReach.toArray.map (.wave s.hero.pos)
    ++ each s.bursting .blast ++ each toll.blows .hit ++ each toll.foes.left .kill ++ each growth.blooms .bloom ++ each found (.loot ·.size)
    ++ when (deeds.xp > 0) .gem ++ when (deeds.fruits > 0) .fruit ++ when deeds.hurt .hurt
    ++ match o with | .ongoing _ => #[] | .dead _ => #[.dead]

/-- 1ステップ -/
flow stepBattle : Action → Battle → Rand (Outcome × Array Cue) :=
  move → strike → suffer → glean → flourish → turnOver → judge → signal

def tend (t : Phase.Tending) (kept : Kept) : TendAct → Phase × Kept × Array Cue
  | .reach hand => (.tending (t.reach hand), kept, #[])
  | .turnPage page => (.tending (t.turnPage page), kept, #[])
  | .depart => (.running (t.depart kept.garden.tree), kept, #[.depart])
  | .uproot spot => (.tending (t.reach .empty), { kept with garden := kept.garden.uproot spot }, #[.uproot])
  | .graft spot part =>
    match kept.garden.plant spot part with
    | none => (.tending (t.reach .empty), kept, #[])
    | some (garden, old) =>
      let hand : Hand := match old with
        | some old => .holding old
        | none => if part ∈ garden.bag then .holding part else .empty
      (.tending (t.reach hand), { kept with garden }, #[.plant])

def stepPhase (p : Phase) (kept : Kept) (i : Input) : Rand (Phase × Kept × Array Cue) := do
  match p with
  | .tending t => return match (t.screen kept).pressed i with
    | some act => tend t kept act
    | none => (.tending t, kept, #[])
  | .running r =>
    let heard := r.screen.receive i
    match heard.act with
    | some .quit => return (.over r.quit, kept.record r.battle, #[.dead])
    | none =>
      let (o, cues) ← stepBattle heard.rest r.battle
      let kept := { kept with garden := kept.garden.gather (o.battle.found.extract r.battle.found.size) }
      let kept := match o with | .ongoing _ => kept | .dead b => kept.record b
      return ((r.advance o).any, kept, cues)
  | .over o => return match (o.screen kept).pressed i with
    | some .goHome => (.tending o.goHome, kept, #[])
    | none => (.over o, kept, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .tending .wake, kept := .fresh, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase, kept, effects } := w
  let ((phase, kept, cues), rng) := stepPhase phase kept i rng
  ({ rng, effects := effects.next phase cues, phase, kept }, cues)
end Game
