import Lean.Elab.Command
import Igata.Crowd
import Igata.Trait
namespace Igata.Model
open Lean Elab Command Parser Parser.Command
open Lean.Parser.Term (bracketedBinder matchAlt)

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
syntax transitionKind := &"transition " <|> &"entry " <|> &"lost "
syntax (docComment)? transitionKind ident (ppSpace bracketedBinder)* " : " sepBy1(ident, " | ") Lean.Parser.Command.declValSimple : machineItem
syntax (docComment)? "machine " ident (ppSpace bracketedBinder)* &" where" manyIndent(ppLine machineItem) : command

private def lower (n : Name) : Name :=
  .mkSimple (n.getString!.decapitalize)

private def rostersOf (bs : Array (TSyntax ``bracketedBinder)) : CommandElabM (Array Ident) := do
  let mut out := #[]
  for b in bs do
    let `(bracketedBinder| ($xs* : Array Nat)) := b | throwErrorAt b "machine が受け取れるのは、名簿 `(名前 : Array Nat)` だけ"
    out := out ++ xs.map fun x => ⟨x.raw⟩
  return out

private def suffixed (s : String) (x : Ident) : Ident := mkIdent (x.getId.appendAfter s)
private def hidden (xs : Array Ident) : CommandElabM (Array (TSyntax ``bracketedBinder)) := xs.mapM fun x => `(bracketedBinder| {$x : Array Nat})

private inductive Following
  | unchanged
  | always (go : Term)
  | whileThere (go : Term)

private partial def following (remaps : Array (Expr × Ident)) (type : Expr) : MetaM Following := do
  let type ← Meta.whnfR type
  let remapOf (e : Expr) : Option Ident := (remaps.find? (·.1 == e)).map (·.2)
  if !remaps.any fun (roster, _) => type.containsFVar roster.fvarId! then return .unchanged
  let inside (t : Expr) (always whileThere : Term → MetaM Term) : MetaM Following := do
    match ← following remaps t with
    | .unchanged => return .unchanged
    | .always go => return .always (← always go)
    | .whileThere go => return .always (← whileThere go)
  match type.getAppFnArgs with
  | (``Ref, #[roster]) => if let some m := remapOf roster then return .whileThere (← `(Crowd.Remap.current $m))
  | (``Option, #[t]) => return ← inside t (fun go => `(Option.map $go)) (fun go => `(fun x => Option.bind x $go))
  | (``Array, #[t]) => return ← inside t (fun go => `(Array.map $go)) (fun go => `(Array.filterMap $go))
  | (head, args) =>
    if let some info := (← getEnv).find? (head ++ `follow) then
      let go ← `($(mkIdent (`_root_ ++ head ++ `follow)) $((args.filterMap remapOf).map fun x => (⟨x.raw⟩ : Term))*)
      return if info.type.getForallBody.isAppOf ``Option then .whileThere go else .always go
  throwError "`{type}` を、入れ替わった後の名簿へ移せない。`follow` を書く"

private structure Loss where
  name : Name
  targets : Array (Option Name)

private def followState (full : Name) (rosters : Array Ident) (canVanish : Bool) (state : Ident) (loss : Option Loss) : CommandElabM Term := do
  let env ← getEnv
  let name := full ++ state.getId
  let kept (t : Term) : CommandElabM Term := if canVanish then `(some $t) else return t
  let fields := getStructureFields env name
  let ways ← liftTermElabM <| Meta.forallTelescope (getStructureCtor env name).type fun xs _ => do
    let remaps := (xs.extract 0 rosters.size).zip (rosters.map (suffixed "Remap"))
    (xs.extract rosters.size xs.size).mapM fun x => do following remaps (← Meta.inferType x)
  let mut now : Array Term := #[]; let mut pointing : Array (Ident × Term) := #[]
  for f in fields, way in ways do
    let old : Term := ⟨mkIdent (`s ++ f)⟩
    match way with
    | .unchanged => now := now.push old
    | .always go => now := now.push (← `($go $old))
    | .whileThere go => now := now.push (mkIdent f); pointing := pointing.push (mkIdent f, ← `($go $old))
  let names := fields.map Lean.mkIdent
  let going ← kept (← `(.$(mkIdent (lower state.getId)):ident { $[$names:ident := $now],* }))
  match pointing.isEmpty, loss with
  | true, none => return going
  | true, some loss => throwErrorAt state "`{state.getId}` は、相手が消えても続けられる。`lost {loss.name.getString!}` は要らない"
  | false, none => throwErrorAt state "`{state.getId}` は、{"、".intercalate (pointing.toList.map fun (f, _) => s!"`{f.getId}`")} の相手が消えると続けられない。`lost` で、見失った時の行き先を書く"
  | false, some loss =>
    let lose := mkIdent (`_root_ ++ loss.name)
    let next := mkIdent (`_root_ ++ loss.name ++ `Next)
    let away ← match loss.targets with
      | #[some only] => kept (← `(.$(mkIdent (lower only)):ident ($lose $(mkIdent `s))))
      | targets => do
        let ends ← targets.mapM fun
          | none => `(Term.matchAltExpr| | .$(mkIdent `gone):ident => none)
          | some t => do `(Term.matchAltExpr| | .$(mkIdent (lower t)):ident x => $(← kept (← `(.$(mkIdent (lower t)):ident x))))
        `(match ($lose $(mkIdent `s) : $next $rosters*) with $ends:matchAlt*)
    pointing.foldrM (init := going) fun (f, asked) going => `(match $asked:term with | some $f:ident => $going | none => $away)

private def defineFollow (m : Ident) (rosters states : Array Ident) (losses : Array (Name × Loss)) : CommandElabM Unit := do
  let full := (← getCurrNamespace) ++ m.getId
  let before := rosters.map (suffixed "Before")
  let canVanish := losses.any (·.2.targets.contains none)
  let s := mkIdent `s
  let alts ← states.mapM fun state => do
    let body ← followState full rosters canVanish state ((losses.find? (·.1 == state.getId)).map (·.2))
    `(Term.matchAltExpr| | .$(mkIdent (lower state.getId)):ident $s:ident => $body)
  let now : Term ← `($m $rosters*)
  let result ← if canVanish then `(Option $now) else pure now
  let remaps ← (before.zip rosters).mapM fun (old, new) => `(bracketedBinder| ($(suffixed "Remap" new) : @& Crowd.Remap $old $new))
  elabCommand (← `(command| def $(mkIdent (m.getId ++ `follow)):ident $(← hidden (before ++ rosters)):bracketedBinder* $remaps:bracketedBinder* ($s : $m $before*) : $result :=
    match $s:ident with $alts:matchAlt*))

elab_rules : command
  | `($[$mdoc:docComment]? machine $m:ident $ps:bracketedBinder* where $items:machineItem*) => do
    let ns ← getCurrNamespace
    let full := ns ++ m.getId
    let rosters ← rostersOf ps
    let before := rosters.map (suffixed "Before")
    let applied (x : Ident) (to : Array Ident) : CommandElabM Term := if to.isEmpty then return ⟨x.raw⟩ else `($x $to*)
    let mut states : Array Name := #[]
    let mut stateNames : Array Ident := #[]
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
          elabCommand (← `(command| $[$doc:docComment]? structure $s $ps:bracketedBinder* where private $(mkIdent `mk):ident :: $fields*))
          giveTraits s ps ids ts
        stateNames := stateNames.push s
        states := states.push s.getId
    if states.isEmpty then throwErrorAt m "machine には state が1つ以上要る"
    let ctors ← states.mapM fun s => do
      let c := mkIdent (lower s); let t ← applied (mkIdent (m.getId ++ s)) rosters
      `(Command.ctor| | $c:ident (state : $t))
    elabCommand (← `(command| $[$mdoc:docComment]? inductive $m $ps:bracketedBinder* where $ctors*))
    let mut transitions : Array Transition := #[]
    let mut losses : Array (Name × Loss) := #[]
    for item in items do
      let `(machineItem| $[$doc:docComment]? $k:transitionKind $t:ident $bs:bracketedBinder* : $ds:ident|* $body:declValSimple) := item | continue
      let kind := (k.raw.reprint.getD "").trimAscii
      let isEntry := kind == "entry"
      let isLost := kind == "lost"
      if isLost && rosters.isEmpty then throwErrorAt k "`lost` を書けるのは、名簿を受け取る machine だけ"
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
      if isLost && bs.size != 1 then throwErrorAt t "lost が受け取れるのは、見失う状態だけ"
      if let some s := source then if isLost && losses.any (·.1 == s) then throwErrorAt t "`{s}` の `lost` は1つだけ"
      let bs ← bs.mapM fun b => return ⟨← b.raw.replaceM fun x => do
        if x.isIdent && states.contains x.getId then return some (← applied ⟨x⟩ (if isLost then before else rosters)) else return none⟩
      let t : Ident := match source with
        | some s => mkIdentFrom t (s ++ t.getId)
        | none => match ds.getElems with
          | #[d] => mkIdentFrom t (d.getId ++ t.getId)
          | _ => t
      let declName := full ++ t.getId
      let mut ret : Term := ⟨mkIdent `Unit⟩
      if let #[some only] := targets then ret ← applied (mkIdent only) rosters
      else
        let next := mkIdent (t.getId ++ `Next)
        let cs ← targets.mapM fun
          | none => `(Command.ctor| | $(mkIdent `gone):ident)
          | some s => do `(Command.ctor| | $(mkIdent (lower s)):ident (state : $(← applied (mkIdent s) rosters)))
        within do elabCommand (← `(command| inductive $next $ps:bracketedBinder* where $cs*))
        ret ← applied next rosters
        unless targets.contains none do
          let alts ← targets.filterMapM fun tg => tg.mapM fun s => do
            let c := mkIdent (lower s)
            `(Term.matchAltExpr| | .$c:ident s => .$c:ident s)
          let any := mkIdent (t.getId ++ `Next ++ `any)
          within do elabCommand (← `(command| def $any $(← hidden rosters):bracketedBinder* (n : $ret) : $(← applied (mkIdent full) rosters) := match n with $alts:matchAlt*))
      let errs := (← get).messages.hasErrors
      within do elabCommand (← `(command| $[$doc:docComment]? def $t:ident $(← hidden (if isLost then before ++ rosters else rosters)):bracketedBinder* $bs:bracketedBinder* : $ret $body:declValSimple))
      let env ← getEnv
      let some info := env.find? declName | continue
      if !errs && (← get).messages.hasErrors then continue
      if targets.size > 1 then
        let used := (info.value?.map (·.getUsedConstants)).getD #[]
        for (tg, d) in targets.zip ds.getElems do
          let c := declName ++ `Next ++ (match tg with | none => `gone | some s => lower s)
          unless used.contains c do throwErrorAt d "`{d.getId}` へ行くと宣言しているが、本体では一度も行かない"
      transitions := transitions.push { name := declName, source := source.map (full ++ ·), targets }
      if let some s := source then if isLost then losses := losses.push (s, { name := declName, targets := targets.map (·.map fun t => .mkSimple t.getString!) })
    if !rosters.isEmpty && !(← get).messages.hasErrors then defineFollow m rosters stateNames losses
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
