import Lean.Elab.Command
import Igata.Theme
import Igata.Save
import Igata.Stage
namespace Igata.Model
open Lean Elab Command

structure RoleInfo where
  name : String
  label : String
deriving Inhabited, Repr, BEq

structure ThemeInfo where
  name : String
  label : String
  colors : Array Nat
deriving Inhabited, Repr, BEq

initialize roleExt : SimplePersistentEnvExtension RoleInfo (Array RoleInfo) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }
def rolesOf (env : Environment) : Array RoleInfo := roleExt.getState env

initialize themeExt : SimplePersistentEnvExtension ThemeInfo (Array ThemeInfo) ←
  registerSimplePersistentEnvExtension { addEntryFn := Array.push, addImportedFn := fun as => as.foldl (· ++ ·) #[] }
def themesOf (env : Environment) : Array ThemeInfo := themeExt.getState env

syntax paletteRole := (docComment)? ident
syntax (docComment)? "palette" &" where" manyIndent(ppLine paletteRole) : command
syntax themeColor := ident " := " num
syntax themeRow := (docComment)? ident &" where" manyIndent(ppLine themeColor)
syntax (docComment)? "themes " ident &" where" manyIndent(ppLine themeRow) : command

private def labelIn (d : Option (TSyntax ``Parser.Command.docComment)) (n : Ident) (what : String) : CommandElabM String := do
  let some d := d | throwErrorAt n "{what}の表示名 `/-- … -/` が無い"
  return labelOf (← getDocStringText d)

private def rolesListed : Ident := mkIdent `paletteRoles
private def written (names : Array String) : Array Term := names.map (quote ·)

elab_rules : command
  | `($[$_:docComment]? palette where $rs:paletteRole*) => do
    unless (rolesOf (← getEnv)).isEmpty do throwError "`palette` は、ゲームに1つだけ書く"
    if rs.isEmpty then throwError "色の役割を1つ以上書く"
    let mut names : Array String := #[]
    for r in rs do
      let `(paletteRole| $[$d:docComment]? $n:ident) := r | throwErrorAt r "「/-- 表示名 -/ 名前」の形で書く"
      let label ← labelIn d n "色"
      let name := n.getId.toString
      if names.contains name then throwErrorAt n "`{name}` は、もう書いてある"
      elabCommand (← `(command| $[$d:docComment]? def $n : Color := Color.ofRole $(quote names.size)))
      names := names.push name
      modifyEnv (roleExt.addEntry · { name, label })
    elabCommand (← `(command| def $rolesListed : List String := [$(written names),*]))

  | `($[$doc:docComment]? themes $t:ident where $rows:themeRow*) => do
    let wanted := (rolesOf (← getEnv)).map (·.name)
    if wanted.isEmpty then throwErrorAt t "先に `palette` で色の役割を書く"
    unless (themesOf (← getEnv)).isEmpty do throwErrorAt t "`themes` は、ゲームに1つだけ書く"
    if rows.isEmpty then throwErrorAt t "テーマを1つ以上書く"
    let mut made : Array (Ident × ThemeInfo) := #[]
    let mut ctors := #[]
    for row in rows do
      let `(themeRow| $[$d:docComment]? $n:ident where $cs:themeColor*) := row | throwErrorAt row "「名前 where」の下に、色を並べる"
      let label ← labelIn d n "テーマ"
      let mut given : Array (String × Nat) := #[]
      for c in cs do
        let `(themeColor| $r:ident := $v:num) := c | throwErrorAt c "「役割 := 0xrrggbb」の形で書く"
        let role := r.getId.toString
        unless wanted.contains role do throwErrorAt r "`{role}` という色の役割は無い。`palette` にあるのは {", ".intercalate wanted.toList}"
        if given.any (·.1 == role) then throwErrorAt r "`{role}` は、もう塗ってある"
        unless v.getNat < 0x1000000 do throwErrorAt v "色は 0x000000 から 0xffffff まで"
        given := given.push (role, v.getNat)
      let missing := wanted.filter fun role => !given.any (·.1 == role)
      unless missing.isEmpty do throwErrorAt n "`{n.getId}` に、{", ".intercalate missing.toList} の色が無い"
      made := made.push (n, { name := n.getId.toString, label, colors := wanted.filterMap fun role => (given.find? (·.1 == role)).map (·.2) })
      ctors := ctors.push (← `(Parser.Command.ctor| $[$d:docComment]? | $n:ident))
    let of (n : Ident) : Ident := mkIdent (t.getId ++ n.getId)
    let all := made.map fun (n, _) => of n
    let each (f : Nat → ThemeInfo → CommandElabM Term) : CommandElabM (Array (TSyntax ``Parser.Term.matchAltExpr)) :=
      made.mapIdxM fun i (n, info) => do `(Parser.Term.matchAltExpr| | $(of n):ident => $(← f i info))
    let places ← each fun i _ => return quote i
    let labels ← each fun _ info => return quote info.label
    let names ← each fun _ info => return quote info.name
    let nexts ← each fun i _ => return all[(i + 1) % all.size]?.getD t
    elabCommand (← `(command| $[$doc:docComment]? inductive $t where $ctors* deriving DecidableEq, Repr))
    elabCommand (← `(command| instance : Listed $t := ⟨#[$all,*], fun a => by cases a <;> simp⟩))
    elabCommand (← `(command| instance : Themed $t := ⟨fun t => match t with $places:matchAlt*⟩))
    elabCommand (← `(command| def $(mkIdent (t.getId ++ `label)) (t : $t) : String := match t with $labels:matchAlt*))
    elabCommand (← `(command| def $(mkIdent (t.getId ++ `next)) (t : $t) : $t := match t with $nexts:matchAlt*))
    elabCommand (← `(command| instance : Savable $t := .ofNames $(quote t.getId.toString) (fun t => match t with $names:matchAlt*) $(all[0]?.getD t)))
    elabCommand (← `(command| theorem $(mkIdent (t.getId ++ `filled)) : $rolesListed = [$(written wanted),*] := rfl))
    for (_, info) in made do modifyEnv (themeExt.addEntry · info)
end Igata.Model
