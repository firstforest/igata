import Lean.Elab.Command
import Igata.Draw
import Igata.Palette
namespace Igata.Model
open Lean Elab Command

structure PictureInfo where
  name : String
  label : String
  orShapes : Bool
deriving Inhabited, Repr, BEq

initialize pictureExt : SimplePersistentEnvExtension PictureInfo (Array PictureInfo) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }
def picturesOf (env : Environment) : Array PictureInfo := pictureExt.getState env

syntax pictureRow := (docComment)? ident (&"or" &"shapes")?
syntax (docComment)? "pictures" &" where" manyIndent(ppLine pictureRow) : command

elab_rules : command
  | `($[$_:docComment]? pictures where $rows:pictureRow*) => do
    unless (picturesOf (← getEnv)).isEmpty do throwError "`pictures` は、ゲームに1つだけ書く"
    if rows.isEmpty then throwError "画像を1つ以上書く"
    let mut names : Array String := #[]
    for row in rows do
      let (d, n, orShapes) ← match row with
        | `(pictureRow| $[$d:docComment]? $n:ident) => pure (d, n, false)
        | `(pictureRow| $[$d:docComment]? $n:ident or shapes) => pure (d, n, true)
        | _ => throwErrorAt row "「/-- 表示名 -/ 名前」か「/-- 表示名 -/ 名前 or shapes」の形で書く"
      let label ← labelIn d n "画像"
      let name := n.getId.toString (escape := false)
      if names.contains name then throwErrorAt n "`{name}` は、もう書いてある"
      let place := quote names.size
      elabCommand (← if orShapes then `(command| $[$d:docComment]? def $n : PictureOrShapes := PictureOrShapes.ofPlace $place)
        else `(command| $[$d:docComment]? def $n : Picture := Picture.ofPlace $place))
      names := names.push name
      modifyEnv (pictureExt.addEntry · { name, label, orShapes })
end Igata.Model
