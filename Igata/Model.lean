import Lean.Elab.Command
import Igata.Trait
namespace Igata.Model
open Lean Elab Command Parser Parser.Command

structure Transition where
  name : Name
  source : Option Name
  targets : Array (Option Name)
deriving Inhabited, Repr

structure Machine where
  name : Name
  states : Array Name
  transitions : Array Transition
deriving Inhabited, Repr

initialize machineExt : SimplePersistentEnvExtension Machine (Array Machine) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

def machines (env : Environment) : Array Machine := machineExt.getState env

declare_syntax_cat machineItem (behavior := both)
syntax (docComment)? &"state " ident (hasTraits)? (&" where" manyIndent(ppLine modelField))? : machineItem
syntax transitionKind := &"transition " <|> &"entry "
syntax (docComment)? transitionKind ident (ppSpace bracketedBinder)* " : " sepBy1(ident, " | ") Lean.Parser.Command.declValSimple : machineItem
syntax (docComment)? "machine " ident &" where" manyIndent(ppLine machineItem) : command

private def lower (n : Name) : Name :=
  .mkSimple (n.getString!.decapitalize)

elab_rules : command
  | `($[$mdoc:docComment]? machine $m:ident where $items:machineItem*) => do
    let ns ← getCurrNamespace
    let full := ns ++ m.getId
    let mut states : Array Name := #[]
    let within (c : CommandElabM Unit) : CommandElabM Unit := do
      elabCommand (← `(namespace $m)); try c finally elabCommand (← `(end $m))
    for item in items do
      if let `(machineItem| $[$doc:docComment]? state $s:ident $[$has:hasTraits]? $[where $fs:modelField*]?) := item then
        let ids : Array Ident := match has with
          | some h => match h with | `(hasTraits| has $ids:ident,*) => ids.getElems | _ => #[]
          | none => #[]
        let ts ← findTraits ids
        let fields := (← traitFields ids ts) ++ (← (fs.getD #[]).mapM fieldBinder)
        within do
          elabCommand (← `(command| $[$doc:docComment]? structure $s where private $(mkIdent `mk):ident :: $fields*))
          giveTraits s #[] ids ts
        states := states.push s.getId
    if states.isEmpty then throwErrorAt m "machine には state が1つ以上要る"
    let ctors ← states.mapM fun s => do
      let c := mkIdent (lower s); let t := mkIdent (m.getId ++ s)
      `(Command.ctor| | $c:ident (state : $t))
    elabCommand (← `(command| $[$mdoc:docComment]? inductive $m where $ctors*))
    let mut transitions : Array Transition := #[]
    for item in items do
      let `(machineItem| $[$doc:docComment]? $k:transitionKind $t:ident $bs:bracketedBinder* : $ds:ident|* $body:declValSimple) := item | continue
      let isEntry := ((k.raw.reprint.getD "").trimAscii == "entry")
      let mut targets : Array (Option Name) := #[]
      for d in ds.getElems do
        if d.getId == `gone then targets := targets.push none
        else if states.contains d.getId then targets := targets.push (some (full ++ d.getId))
        else throwErrorAt d "`{d.getId}` は {m.getId} の状態ではない。状態: {states.toList}"
      let mut source : Option Name := none
      for b in bs do
        if let `(bracketedBinder| ($_* : $ty:ident)) := b then
          if source.isNone && states.contains ty.getId then source := some ty.getId
      if isEntry && source.isSome then throwErrorAt t "entry は状態を受け取れない。transition と書く"
      if !isEntry && source.isNone then throwErrorAt t "transition は、出発する状態を引数に取る"
      let t : Ident := match source with
        | some s => mkIdentFrom t (s ++ t.getId)
        | none => match ds.getElems with
          | #[d] => mkIdentFrom t (d.getId ++ t.getId)
          | _ => t
      let declName := full ++ t.getId
      let mut ret : Term := ⟨mkIdent `Unit⟩
      if let #[some only] := targets then ret := mkIdent only
      else
        let next := mkIdent (t.getId ++ `Next)
        let cs ← targets.mapM fun
          | none => `(Command.ctor| | $(mkIdent `gone):ident)
          | some s => `(Command.ctor| | $(mkIdent (lower s)):ident (state : $(mkIdent s)))
        within do elabCommand (← `(command| inductive $next where $cs*))
        ret := next
        unless targets.contains none do
          let alts ← targets.filterMapM fun tg => tg.mapM fun s => do
            let c := mkIdent (lower s)
            `(Term.matchAltExpr| | .$c:ident s => .$c:ident s)
          let any := mkIdent (t.getId ++ `Next ++ `any)
          within do elabCommand (← `(command| def $any (n : $next) : $(mkIdent full) := match n with $alts:matchAlt*))
      let errs := (← get).messages.hasErrors
      within do elabCommand (← `(command| $[$doc:docComment]? def $t:ident $bs:bracketedBinder* : $ret $body:declValSimple))
      let env ← getEnv
      let some info := env.find? declName | continue
      if !errs && (← get).messages.hasErrors then continue
      if targets.size > 1 then
        let used := (info.value?.map (·.getUsedConstants)).getD #[]
        for (tg, d) in targets.zip ds.getElems do
          let c := declName ++ `Next ++ (match tg with | none => `gone | some s => lower s)
          unless used.contains c do throwErrorAt d "`{d.getId}` へ行くと宣言しているが、本体では一度も行かない"
      transitions := transitions.push { name := declName, source := source.map (full ++ ·), targets }
    modifyEnv (machineExt.addEntry · { name := full, states := states.map (full ++ ·), transitions })

private partial def unprintable (top n : Name) : StateT (NameSet × Array Name) TermElabM Unit := do
  if n.getRoot != top || (← get).1.contains n then return
  modify fun s => (s.1.insert n, s.2)
  let env ← getEnv
  let some c := env.find? n | return
  match c with
  | .inductInfo i =>
    if ← Meta.isProp i.type.getForallBody then return
    let known ← Meta.forallTelescope i.type fun xs _ => do
      return !(← (← Meta.getGlobalInstancesIndex).getUnify (← Meta.mkAppM ``Repr #[mkAppN (← Meta.mkConstWithFreshMVarLevels n) xs])).isEmpty
    if known then return
    for ctor in i.ctors do
      for d in ((env.find? ctor).map (·.type.getUsedConstants)).getD #[] do unprintable top d
    if i.type.getForallBody.isProp then return
    modify fun s => (s.1, s.2.push n)
  | .defnInfo d => if d.type.isSort then for d in d.value.getUsedConstants do unprintable top d
  | _ => return

elab "printable " m:ident : command => do
  let root ← liftCoreM <| realizeGlobalConstNoOverload m
  let (_, _, names) ← liftTermElabM <| (unprintable root.getRoot root).run ({}, #[])
  for n in names do elabCommand (← `(deriving instance Repr for $(mkIdent (`_root_ ++ n))))

end Igata.Model
