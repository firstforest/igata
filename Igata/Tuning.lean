import Lean.Elab.Declaration
import Igata.Knob
namespace Igata

namespace Model
open Lean Elab Command Parser Parser.Command

structure KnobInfo where
  name : String
  label : String
  lo : Float
  hi : Float
  default : Float
  color : Bool := false
deriving Inhabited, Repr

initialize knobExt : SimplePersistentEnvExtension KnobInfo (Array KnobInfo) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }
def knobs (env : Environment) : Array KnobInfo := knobExt.getState env

initialize tuningExt : SimplePersistentEnvExtension Name (Array Name) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }

syntax knobNumber := scientificLit <|> numLit
def isTuning (env : Environment) (n : Name) : Bool := (tuningExt.getState env).contains n

syntax knobColor := &"color"
syntax knobRange := knobNumber " .. " knobNumber
syntax knobField := atomic((docComment)? ident " : ") (knobColor <|> knobRange) " := " knobNumber
syntax (docComment)? "tuning " ident &" where" manyIndent(ppLine knobField) : command

private def value (s : Syntax) : CommandElabM Float := do
  let s := s[0]
  if let some n := s.isNatLit? then return n.toFloat
  if let some (m, sign, e) := s.isScientificLit? then return Float.ofScientific m sign e
  throwErrorAt s "数を書く"

elab_rules : command
  | `($[$doc:docComment]? tuning $m:ident where $fs:knobField*) => do
    if fs.size < 2 then throwErrorAt m "つまみは2つ以上書く。1つだけだと、画面から値を渡せない"
    let mut fields := #[]
    let mut names : Array Ident := #[]
    let mut reads : Array Term := #[]
    for f in fs do
      let `(knobField| $[$d:docComment]? $n:ident : $r := $v:knobNumber) := f | throwErrorAt f "「名前 : 下限 .. 上限 := 初期値」か「名前 : color := 色」の形で書く"
      let dv ← value v
      let (ty, read, lo, hi, color) ← match r with
        | `(knobRange| $lo:knobNumber .. $hi:knobNumber) => do
          let loT : Term := ⟨lo.raw[0]⟩; let hiT : Term := ⟨hi.raw[0]⟩
          pure (← `(Knob $loT $hiT), ← `(Knob.read), ← value lo, ← value hi, false)
        | _ => pure (← `(Color), ← `(Color.read), 0, 16777215, true)
      unless lo ≤ dv && dv ≤ hi do throwErrorAt v "初期値が範囲の外にある"
      fields := fields.push (← `(Command.structSimpleBinder| $[$d:docComment]? $n:ident : $ty))
      reads := reads.push read
      names := names.push n
      let label ← match d with | some d => pure (← getDocStringText d) | none => pure n.getId.toString
      modifyEnv (knobExt.addEntry · { name := n.getId.toString, label := label.trimAscii.toString, lo, hi, default := dv, color })
    elabCommand (← `(command| $[$doc:docComment]? class $m where $(mkIdent `mk):ident :: $fields*))
    modifyEnv (tuningExt.addEntry · ((← getCurrNamespace) ++ m.getId))
    elabCommand (← `(command| export $m ($names*)))
    let dec := mkIdent (m.getId ++ `decode)
    let made : Array Term := names.map (⟨·.raw⟩)
    let mut body : Term ← `(some ⟨$made,*⟩)
    for ((n, read), i) in (names.zip reads).zipIdx.reverse do
      body ← `(Option.bind ($read a $(quote i)) fun $n:ident => $body)
    let ty ← `(Option $(⟨m.raw⟩))
    elabCommand (← `(command| @[export $(mkIdent `game_tuning):ident]
      def $dec (a : FloatArray) : $ty := $body))

private def isTuningBinder (binder : Syntax) : CommandElabM Bool := do
  let `(bracketedBinder| [$[$_ :]? $ty:ident]) := binder | return false
  return (← liftCoreM <| realizeGlobalConst ty <|> pure []).any (isTuning (← getEnv))

@[command_elab declaration] def compileTunedAsPlainFunction : CommandElab := fun stx => do
  unless stx[1].isOfKind ``Command.definition do throwUnsupportedSyntax
  let classes := ((← getScope).varDecls.map (·.raw) ++ stx[1][2][0].getArgs).filter (·.isOfKind ``Term.instBinder)
  if classes.isEmpty || !(← classes.allM isTuningBinder) then throwUnsupportedSyntax
  let tag ← `(Term.attrInstance| nospecialize)
  let tags : Syntax ← match stx[0][1].getOptional? with
    | some old => pure (old.modifyArg 1 fun list => list.setArgs (list.getArgs ++ #[mkAtom ",", tag]))
    | none => `(Term.attributes| @[$tag])
  elabDeclaration (stx.modifyArg 0 (·.setArg 1 (mkNullNode #[tags])))
end Model
end Igata
