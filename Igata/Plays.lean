import Lean.Elab.Command
import Igata.Music
namespace Igata.Model
open Lean Elab Command

elab "plays " f:ident : command => do
  let music := mkCIdent (← liftCoreM <| realizeGlobalConstNoOverload f)
  let inGame (n : Name) := do return mkCIdent ((← getCurrNamespace) ++ n)
  elabCommand (← `(command| @[export $(mkIdent `game_music):ident] def $(mkIdent `played) [$(← inGame `Tuning)] (w : $(← inGame `World)) : FloatArray := Playing.encode ($music w)))
end Igata.Model
