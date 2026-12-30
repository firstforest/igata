import Lean.Elab.Command
import Igata.Draw
import Igata.Palette
namespace Igata.Model
open Lean Elab Command

structure PictureInfo where
  name : String
  label : String
deriving Inhabited, Repr, BEq

initialize pictureExt : SimplePersistentEnvExtension PictureInfo (Array PictureInfo) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }
def picturesOf (env : Environment) : Array PictureInfo := pictureExt.getState env

syntax pictureRow := (docComment)? ident " (" ident " : " term ")" " := " term
syntax (docComment)? "pictures" &" where" manyIndent(ppLine pictureRow) : command

elab_rules : command
  | `($[$_:docComment]? pictures where $rows:pictureRow*) => do
    unless (picturesOf (← getEnv)).isEmpty do throwError "`pictures` は、ゲームに1つだけ書く"
    if rows.isEmpty then throwError "絵を1つ以上書く"
    let mut names : Array String := #[]
    let mut samples : Array Term := #[]
    for row in rows do
      let `(pictureRow| $[$d:docComment]? $n:ident ($a:ident : $t:term) := $shapes:term) := row | throwErrorAt row "「/-- 表示名 -/ 名前 (様子 : 型) := 図形」の形で書く"
      let label ← labelIn d n "絵"
      let name := n.getId.toString (escape := false)
      if name.toList.any ("/\\:.".toList.contains ·) then throwErrorAt n "絵の名前は、ファイルの名前になるので、記号を入れない"
      if names.contains name then throwErrorAt n "`{name}` は、もう書いてある"
      elabCommand (← `(command| $[$d:docComment]? def $n : Picture $t := Picture.drawnBy $(quote names.size) fun ($a : $t) => ($shapes : Vec2 → Sketch Unit)))
      names := names.push name
      samples := samples.push (← `(Picture.sample $n ({} : $t)))
      modifyEnv (pictureExt.addEntry · { name, label })
    elabCommand (← `(command| @[export $(mkIdent `game_pictures):ident] def $(mkIdent `pictured) (_ : Unit) : FloatArray := Picture.gallery [$samples,*]))
end Igata.Model
