import Igata.Basic
namespace Igata

syntax "expect " term : term
macro_rules
  | `(expect $p) => do
    let says := Lean.Syntax.mkStrLit (((p.raw.getSubstring? (withLeading := false) (withTrailing := false)).map (·.toString)).getD "条件")
    let sides (a b : Lean.Term) := `(if $p then pure () else throw s!"{$says} が破れた。左は {repr $a}、右は {repr $b}")
    match p with
    | `($a = $b) | `($a ≠ $b) | `($a < $b) | `($a ≤ $b) | `($a > $b) | `($a ≥ $b) | `($a == $b) => sides a b
    | _ => `(if $p then pure () else throw s!"{$says} が破れた")

structure Play (World Cue : Type) where
  world : World
  tick : Nat := 0
  held : UInt32 := 0
  lastCues : Array Cue := #[]

structure Law (World Cue : Type) where
  name : String
  holds : World → World → Array Cue → Except String Unit

structure Rules (World Cue : Type) where
  step : World → Input → World × Array Cue
  laws : Array (Law World Cue)

def Rules.broken (r : Rules World Cue) (before after : World) (cues : Array Cue) : Option String :=
  r.laws.findSome? fun l => match l.holds before after cues with
    | .ok _ => none
    | .error e => some s!"{l.name}\t{e}"

abbrev Script (World Cue : Type) := ReaderT (Rules World Cue) (StateT (Play World Cue) (ExceptT String (StateM Nat)))

namespace Script
variable {World Cue held : Type} [Holds held]

private def middle : OnScreen := ⟨480, 270⟩

private def press (held : UInt32) (pointer : OnScreen := middle) : Script World Cue Unit := do
  let p ← get
  let input := { held, fresh := held &&& ~~~p.held, pointer }
  let (world, cues) := (← read).step p.world input
  let tick := p.tick + 1
  set tick
  if let some e := (← read).broken p.world world cues then throw (e.replace "\t" ": ")
  set { world, tick, held, lastCues := cues : Play World Cue }

def hold (keys : List held) (steps : Nat) (pointing : OnScreen := middle) : Script World Cue Unit := do
  for _ in [0:steps] do press (Input.bitsOf Holds.bits keys) pointing

def aim (key : held) (places : List OnScreen) : Script World Cue Unit := do
  for place in places do press (Holds.bits key) place
  press 0

def click {held : Type} [Holds held] (place : OnScreen) : Script World Cue Unit := do
  press (Holds.pointed (held := held)) place
  press 0

def ui (keys : List UiKey) (steps : Nat) : Script World Cue Unit := do
  for _ in [0:steps] do press (Input.bitsOf UiKey.bits keys)

def wait (steps : Nat) : Script World Cue Unit := do
  for _ in [0:steps] do press 0

def waitFor (what : String) (steps : Nat) (happens : World → Array Cue → Bool) : Script World Cue Unit := do
  for _ in [0:steps] do
    press 0
    let p ← get
    if happens p.world p.lastCues then return
  throw s!"{steps}ステップ待っても「{what}」が起こらない"

def world : Script World Cue World := return (← get).world
end Script

structure Scenario (World Cue : Type) where
  name : String
  start : World
  script : Script World Cue Unit

structure Suite (World Cue : Type) extends Rules World Cue where
  scenarios : Array (Scenario World Cue)

def Suite.run (s : Suite World Cue) (k : UInt32) : String :=
  match s.scenarios[k.toNat]? with
  | none => ""
  | some c => match (((c.script.run s.toRules).run { world := c.start }).run.run 0) with
    | (.ok _, tick) => s!"ok\t{c.name}\t{tick}\t"
    | (.error e, tick) => s!"broken\t{c.name}\t{tick}\t{e}"
end Igata
