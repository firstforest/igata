import Lean.Elab.Command
import Lean.Elab.Deriving.Basic
import Igata.Save
namespace Igata.Model
open Lean Elab Command

private def deriveSavable (names : Array Name) : CommandElabM Bool := do
  let #[name] := names | return false
  let env ← getEnv
  let some info := getStructureInfo? env name | throwError "`{name}` は保存できない。保存できるのは、フィールドだけを持つ structure"
  if isPrivateName (getStructureCtor env name).name then throwError "`{name}` は保存できない。作り方を限っている物を、保存した文字から作ることになる"
  let fields := info.fieldNames.map fun f => (f.toString, mkIdent f, mkCIdent (name ++ f))
  let shapes ← fields.mapM fun (label, _, get) => `($(quote (label ++ ":")) ++ Savable.shapeOfField $get)
  let writes ← fields.mapM fun (_, _, get) => `(Savable.write ($get a))
  let given := fields.map fun (_, f, _) => f
  let made ← `(some (($(mkCIdent (getStructureCtor env name).name) $given* : $(mkCIdent name)), words))
  let read ← given.foldrM (init := made) fun f rest => `((Savable.read words).bind fun ($f, words) => $rest)
  elabCommand (← `(instance : Savable $(mkCIdent name) where
    shape := "{" ++ ",".intercalate [$shapes,*] ++ "}"
    write a := List.flatten [$writes,*]
    read words := $read))
  return true

initialize registerDerivingHandler ``Savable deriveSavable

elab "saves " f:ident : command => do
  let field ← liftCoreM <| realizeGlobalConstNoOverload f
  let world := (← getCurrNamespace) ++ `World
  unless field.getPrefix == world && (← getEnv).isProjectionFn field do throwErrorAt f "保存できるのは World のフィールド。`saves World.フィールド` と書く"
  let (world, name) := (mkCIdent world, mkIdent (.mkSimple field.getString!))
  elabCommand (← `(command| @[export $(mkIdent `game_saved):ident] def $(mkIdent `saved) (w : $world) : String := Savable.save ($(mkCIdent field) w)))
  elabCommand (← `(command| @[export $(mkIdent `game_restore):ident] def $(mkIdent `restore) (w : $world) (text : String) : Option $world :=
    (Savable.load text).map fun kept => { w with $name:ident := kept }))
end Igata.Model
