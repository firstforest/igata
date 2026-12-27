import Lean.Elab.Command
import Igata.Basic
namespace Igata.Model
open Lean Elab Command Parser Parser.Command

def signals : List String :=
  "ABCDEFGHIJKLMNOPQRSTUVWXYZ".toList.map (s!"Key{·}") ++ (List.range 10).map (s!"Digit{·}")
    ++ (["Arrow", "Stick", "Swipe"].flatMap fun kind => ["Left", "Right", "Up", "Down"].map (kind ++ ·))
    ++ ["Enter", "Space", "Backspace", "Escape", "Tab", "ShiftLeft", "ShiftRight", "Pointer"]

def mostControls : Nat := 31

syntax control := atomic((docComment)? ident " := ") sepBy1(ident, ", ")
syntax (docComment)? "controls " ident &" where" manyIndent(ppLine control) : command

elab_rules : command
  | `($[$doc:docComment]? controls $m:ident where $cs:control*) => do
    if cs.size > mostControls then throwErrorAt m "操作は{mostControls}個まで"
    let mut names : Array Ident := #[]
    let mut ctors := #[]
    let mut lines : Array String := #[]
    let mut taken : Array (Name × Name) := #[]
    for c in cs do
      let `(control| $[$d:docComment]? $n:ident := $ss:ident,*) := c | throwErrorAt c "「名前 := 入力, 入力」の形で書く"
      let some d := d | throwErrorAt n "操作の表示名 `/-- … -/` が無い"
      for s in ss.getElems do
        unless signals.contains s.getId.toString do throwErrorAt s "`{s.getId}` という入力は無い。書けるのは {", ".intercalate signals}"
        if let some (_, owner) := taken.find? (·.1 == s.getId) then throwErrorAt s "`{s.getId}` は、もう `{owner}` に使っている"
        taken := taken.push (s.getId, n.getId)
      let label := (← getDocStringText d).trimAscii.toString
      lines := lines.push s!"{n.getId}\t{label}\t{" ".intercalate (ss.getElems.toList.map (·.getId.toString))}"
      ctors := ctors.push (← `(Command.ctor| $d:docComment | $n:ident))
      names := names.push n
    elabCommand (← `(command| $[$doc:docComment]? inductive $m where $ctors* deriving DecidableEq))
    let alts ← names.zipIdx.mapM fun (n, i) => do
      let c := mkIdent (m.getId ++ n.getId)
      `(Term.matchAltExpr| | $c:ident => $(quote i))
    elabCommand (← `(command| instance : Controls $m where place k := match k with $alts:matchAlt*))
    elabCommand (← `(command| @[export $(mkIdent `game_controls):ident]
      def $(mkIdent (m.getId ++ `listed)) (_ : Unit) : String := $(quote ("\n".intercalate lines.toList))))
end Igata.Model
