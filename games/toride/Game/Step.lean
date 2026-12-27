import Game.Move
import Game.Settle
import Game.Screen
namespace Game
open Igata

variable [Tuning]

/-- 決着を見る -/
stage judge (toll : @& Toll names) (settled : @& Settled) : Outcome :=
  match toll.keeps with
  | { mine := none, .. } => .settled settled.battle .lost
  | { theirs := none, .. } => .settled settled.battle .won
  | _ => .ongoing settled.battle

/-- 知らせる -/
stage signal (c : @& Commanded) (s : @& Scene names) (toll : @& Toll names) (o : @& Outcome) : Array Cue :=
  let when (b : Bool) (cue : Cue) : Array Cue := if b then #[cue] else #[]
  let fallen := toll.units.mine.left ++ toll.units.theirs.left
  c.said ++ when s.fired .shoot ++ when (s.income > 0) .income ++ when s.born.mine.isSome .born
    ++ (#[Side.mine, .theirs].filterMap fun side => let hurt := toll.hurt.get side; if hurt.isEmpty then none else some (.wound side hurt)) ++ toll.hurtKeeps.map .keepHurt ++ when (!fallen.isEmpty) (.fallen fallen)
    ++ match o with | .ongoing _ => #[] | .settled _ .won => #[.won] | .settled _ .lost => #[.lost]

/-- 1ステップ -/
flow stepBattle : Ui.Received DeskAct Action → Battle → Rand (Outcome × Array Cue) :=
  command → decide → move → strike → suffer → muster → judge → signal

/-- 始めの駒 -/
structure Recruit where
  kind : Kind
  pos : Vec2
  firstOre : OreId

def recruits (side : Side) : Array Recruit :=
  let inward := (landSize * (0.5 : Float) - keepPlace side).angle
  let ring (n : Nat) (r : Float) (kind : Kind) : Array Recruit := (List.finRange n).toArray.map fun k =>
    { kind, pos := slideAlongRocks (keepPlace side) (keepPlace side + Vec2.polar (r + (k.val / 12).fastFloat * 16) (inward + ((k.val % 12).fastFloat - 1.5) * 0.35))
      firstOre := { side, number := ⟨k.val % oresPerSide, Nat.mod_lt _ (by decide)⟩ } }
  ring 4 60 .worker ++ ring firstSwords.nat 90 (.soldier .sword)

def Army.fresh (recruits : Array Recruit) (gold : Nat) (health : Pos) : Army (.range recruits.size) foes :=
  { units := (Crowd.numbered recruits).map fun r => .raised r.kind r.pos r.firstOre, gold
    keep := { health := .full health, reload := none, forge := .cold .build } }

def Battle.between (mine theirs : Array Recruit) (gold : Both fun _ => Nat) (health : Both fun _ => Pos) : Battle :=
  { clock := 0, names := ⟨.range mine.size, .range theirs.size⟩, shots := ⟨#[], #[]⟩, chosen := #[]
    armies := ⟨.fresh mine gold.mine health.mine, .fresh theirs gold.theirs health.theirs⟩
    desk := { grip := .loose .empty, eye := (onLand { focus := keepPlace .mine, zoom }).focus, manner := .fighting }
    rival := .gathering .wake, nextName := max mine.size theirs.size }

def Battle.fresh : Battle := .between (recruits .mine) (recruits .theirs) ⟨100, 100⟩ ⟨850, 850⟩

def stepPhase (p : Phase) (i : Input) : Rand (Phase × Array Cue) := do
  match p with
  | .title t => return match t.screen.pressed i with
    | some .start => (.playing (t.begin .fresh), #[.start])
    | none => (.title t, #[])
  | .playing p =>
    let (o, cues) ← stepBattle (p.battle.screen.receive i) p.battle
    return ((p.advance o).any, cues)
  | .over o => return match o.screen.pressed i with
    | some .leave => (.title o.leave, #[.choose])
    | none => (.over o, #[])

@[export game_init] def init (seed : UInt32) : World := { rng := ⟨seed⟩, phase := .title .boot, effects := {} }

@[export game_step] def step [Tuning] (w : World) (i : Input) : World × Array Cue :=
  let { rng, phase, effects } := w
  let ((phase, cues), rng) := stepPhase phase i rng
  ({ rng, phase, effects := if phase matches .title _ then {} else effects.next cues }, cues)
end Game
