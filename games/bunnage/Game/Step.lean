import Game.Move
import Game.Settle
import Game.Screen
namespace Game
open Igata

variable [Tuning]

/-- 決着を見る -/
stage judge (toll : @& Toll names) (settled : @& Settled) : Outcome :=
  if toll.hero.isNone then .settled settled.battle .lost
  else if toll.bodies.left.any (·.kind = .foe .dragon) then .settled settled.battle .won
  else .ongoing settled.battle

/-- 知らせる -/
stage signal (h : @& Handled names) (s : @& Scene names) (toll : @& Toll names) (settled : @& Settled) (o : @& Outcome) : Array Cue :=
  let when (b : Bool) (cue : Cue) : Array Cue := if b then #[cue] else #[]
  let each {α : Type} (xs : Array α) (cue : Array α → Cue) : Array Cue := if xs.isEmpty then #[] else #[cue xs]
  h.said ++ when s.slipped .slip ++ when s.kicked .kick ++ when (!s.flames.isEmpty && settled.battle.clock % 6 = 0) .flame
    ++ each s.thuds .thud ++ each s.stomps .stomp ++ each s.blasts .blast ++ each toll.blows .hit ++ each toll.bodies.left .wreck
    ++ when (toll.hero.any fun hero => hero.health.now.val < s.hero.health.now.val) .hurt ++ settled.grown.map .levelUp
    ++ match o with | .ongoing _ => #[] | .settled _ .won => #[.won] | .settled _ .lost => #[.lost]

/-- 1ステップ -/
flow stepBattle : Action → Battle → Outcome × Array Cue :=
  survey → handle → move → strike → suffer → turnOver → judge → signal

def Battle.fresh : Battle := .with (.atLevel .first (land.tiles.center land.start)) ((List.finRange land.seeds.size).toArray.map SeedId.plant)

def stepPhase (p : Phase) (records : Records Best) (i : Input) : Phase × Records Best × Array Cue :=
  match p with
  | .title t => match (t.screen (records.of? land.mark)).pressed i with
    | some .start => (.playing (t.begin .fresh), records, #[.start])
    | none => (.title t, records, #[])
  | .playing p =>
    let (outcome, cues) := stepBattle i.withoutScreen p.battle
    let records := match outcome with
      | .settled b .won => records.record land.mark { steps := b.clock } Best.both
      | _ => records
    ((p.advance outcome).any, records, cues)
  | .settling s => (s.settle.any, records, #[])
  | .over o => match (o.screen (records.of? land.mark)).pressed i with
    | some .leave => (.title o.leave, records, #[])
    | none => (.over o, records, #[])

@[export game_init] def init (_seed : UInt32) : World := { phase := .title .boot, records := .blank, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let (phase, records, cues) := stepPhase w.phase w.records i
  ({ phase, records, effects := w.effects.next phase cues }, cues)
end Game
