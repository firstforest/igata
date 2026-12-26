import Igata.Basic
namespace Igata

/-- 成り立つか確かめ、破れたら両辺の値を添える -/
syntax "expect " term : term
macro_rules
  | `(expect $p) => do
    let says := Lean.Syntax.mkStrLit (((p.raw.getSubstring? (withLeading := false) (withTrailing := false)).map (·.toString)).getD "条件")
    let sides (a b : Lean.Term) := `(if $p then pure () else throw s!"{$says} が破れた。左は {repr $a}、右は {repr $b}")
    match p with
    | `($a = $b) | `($a ≠ $b) | `($a < $b) | `($a ≤ $b) | `($a > $b) | `($a ≥ $b) | `($a == $b) => sides a b
    | _ => `(if $p then pure () else throw s!"{$says} が破れた")

/-- 進めている途中 -/
structure Play (World Cue : Type) where
  world : World
  tick : Nat := 0
  held : UInt32 := 0
  /-- 直前の1ステップで出た合図 -/
  cues : Array Cue := #[]

/-- いつでも成り立つこと。1ステップの前と後を見る -/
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
variable {World Cue : Type}

private def press (held : UInt32) : Script World Cue Unit := do
  let p ← get
  let input := { held, fresh := held &&& ~~~p.held, pointer := ⟨480, 270⟩ }
  let (world, cues) := (← read).step p.world input
  let tick := p.tick + 1
  set tick
  if let some e := (← read).broken p.world world cues then throw (e.replace "\t" ": ")
  set { world, tick, held, cues : Play World Cue }

private def mask (buttons : List Button) : UInt32 := buttons.foldl (· ||| ·.mask) 0

/-- 押したまま進める -/
def hold (buttons : List Button) (steps : Nat) : Script World Cue Unit := do
  for _ in [0:steps] do press (mask buttons)

def wait (steps : Nat) : Script World Cue Unit := hold [] steps

/-- 起こるまで待つ。`steps` のうちに起こらなければ破れ -/
def waitFor (what : String) (steps : Nat) (happens : World → Array Cue → Bool) : Script World Cue Unit := do
  for _ in [0:steps] do
    let p ← get
    if happens p.world p.cues then return
    press 0
  let p ← get
  unless happens p.world p.cues do throw s!"{steps}ステップ待っても「{what}」が起こらない"

def world : Script World Cue World := return (← get).world
end Script

/-- 筋書き -/
structure Scenario (World Cue : Type) where
  name : String
  start : World
  script : Script World Cue Unit

structure Suite (World Cue : Type) extends Rules World Cue where
  scenarios : Array (Scenario World Cue)

/-- `k` 番目の筋書きの名前と、破れたステップと、破れ方。`k` が終わりを過ぎたら空 -/
def Suite.run (s : Suite World Cue) (k : UInt32) : String :=
  match s.scenarios[k.toNat]? with
  | none => ""
  | some c => match (((c.script.run s.toRules).run { world := c.start }).run.run 0) with
    | (.ok _, tick) => s!"{c.name}\t{tick}\t"
    | (.error e, tick) => s!"{c.name}\t{tick}\t{e}"
end Igata
