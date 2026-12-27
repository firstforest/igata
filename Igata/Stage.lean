import Lean.Elab.Command
import Igata.Emits
namespace Igata.Model
open Lean Elab Command Parser Parser.Command Meta

structure Reading where
  path : Name
  label : String
deriving Inhabited, Repr

structure StageInfo where
  name : Name
  label : String
  gathers : Option (Term × Term)
deriving Inhabited

structure SystemInfo where
  goal : Name
  name : Name
  reads : Array Reading
deriving Inhabited, Repr

structure Handover where
  giver : Option Name
  taker : Option Name
  type : String
deriving Inhabited, Repr

structure FlowInfo where
  name : Name
  label : String
  stages : Array Name
  handovers : Array Handover
deriving Inhabited, Repr

initialize stageExt : SimplePersistentEnvExtension StageInfo (Array StageInfo) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

initialize systemExt : SimplePersistentEnvExtension SystemInfo (Array SystemInfo) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

initialize flowExt : SimplePersistentEnvExtension FlowInfo (Array FlowInfo) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

variable {α : Type}

private def latest (nameOf : α → Name) (all : Array α) : Array α :=
  let place (a : α) := all.findIdx? (nameOf · == nameOf a)
  let newest := all.foldl (init := ({} : NameMap α)) fun m a => m.insert (nameOf a) a
  all.zipIdx.filterMap fun (a, k) => if place a == some k then newest.find? (nameOf a) else none

private def declaration (kind name : Name) : Name := name ++ `declared ++ kind

private def declareAs (kind name : Name) : CommandElabM Unit := do
  elabCommand (← `(command| theorem $(mkIdent (`_root_ ++ declaration kind name)):ident : True := trivial))

private def declaredAs (kind : Name) (nameOf : α → Name) (env : Environment) (all : Array α) : Array α :=
  latest nameOf (all.filter fun a => env.contains (declaration kind (nameOf a)))

def flows (env : Environment) : Array FlowInfo := declaredAs `flow (·.name) env (flowExt.getState env)
def stages (env : Environment) : Array StageInfo := declaredAs `stage (·.name) env (stageExt.getState env)
def systems (env : Environment) : Array SystemInfo := declaredAs `system (·.name) env (systemExt.getState env)
def stagesSince (before after : Environment) : Array StageInfo := (stageExt.getState after).extract (stageExt.getState before).size
def systemsSince (before after : Environment) : Array SystemInfo := (systemExt.getState after).extract (systemExt.getState before).size

syntax (docComment)? "stage " ident (ppSpace bracketedBinder)+ " : " term (declVal)? : command
syntax (docComment)? "system " ident " in " ident (&" reads " sepBy1(ident, ", "))? Lean.Parser.Command.declValSimple : command
syntax "assemble " ident : command
syntax (docComment)? "flow " ident " : " term " := " sepBy1(ident, " → ") : command

def labelOf (doc : String) : String :=
  ((doc.trimAscii.toString.splitOn "\n")[0]!.splitOn "。")[0]!

private def shortName (path : Name) : Name := .mkSimple path.getString!

private def identNamed (n : Name) (stx : Syntax) : Option Syntax :=
  stx.find? fun s => s.isIdent && s.getId.getRoot == n

private def sceneStructure (scene : Expr) : MetaM Name := do
  let .const n _ := (← whnf scene).getAppFn | throwError "段が受け取るのは、structure で宣言した型だけ"
  unless isStructure (← getEnv) n do throwError "段が受け取るのは、structure で宣言した型だけ"
  return n

elab "readingOnly% " "[" paths:ident,* "] " s:ident body:term:max : term <= expected => do
  let paths := paths.getElems
  let scene ← Term.elabTerm s none
  let some sceneDecl := (← getLCtx).find? scene.fvarId! | throwError "段が受け取る物が無い"
  let struct ← sceneStructure sceneDecl.type
  let typed (at_ : Syntax) (path : Name) : TermElabM (Name × Expr × Expr) := do
    let view ← Term.elabTermAndSynthesize (mkIdentFrom at_ (s.getId ++ path)) none
    let type ← instantiateMVars (← inferType view)
    if type.containsFVar scene.fvarId! then throwErrorAt at_ "`{path}` の型は、段が受け取る値で変わるので読めない"
    return (shortName path, type, view)
  let declared ← paths.mapM fun p => typed p p.getId
  for ((n, _, _), k) in declared.zipIdx do
    if (declared.extract 0 k).any (·.1 == n) then throwErrorAt paths[k]! "`{n}` という名前で2つ読んでいる"
  let undeclared ← ((getStructureFields (← getEnv) struct).filter fun f => !declared.any (·.1 == f)).filterMapM fun f => do
    try return some (← typed s f) catch _ => return none
  let locals (vs : Array (Name × Expr × Expr)) : Array (Name × (Array Expr → TermElabM Expr)) := vs.map fun (n, t, _) => (n, fun _ => pure t)
  withLCtx ((← getLCtx).erase scene.fvarId!) (← getLocalInstances) do
    withLocalDeclsD (locals undeclared ++ locals declared) fun xs => do
      let hidden := xs.extract 0 undeclared.size
      let shown := xs.extract undeclared.size xs.size
      let e ← Term.elabTermEnsuringType body expected
      Term.synthesizeSyntheticMVarsNoPostponing
      let e ← instantiateMVars e
      for (x, n, _) in hidden.zip undeclared do
        if e.containsFVar x.fvarId! then throwErrorAt ((identNamed n body).getD body) "`{n}` を読むなら、`reads` に書く"
      unless e.hasSyntheticSorry do
        for (x, p) in shown.zip paths do
          unless e.containsFVar x.fvarId! do throwErrorAt p "`{p.getId}` を読むと宣言しているが、本体では読まない"
      return mkAppN (← mkLambdaFVars shown e) (declared.map (·.2.2))

private def sceneOf : Expr → Option Name
  | .forallE _ t b _ => (sceneOf b).or t.consumeMData.getAppFn.constName?
  | _ => none

private def readingOf (struct path : Name) : CommandElabM Reading := do
  let env ← getEnv
  let mut owner := struct
  let mut labels : Array String := #[]
  for part in path.components do
    let field := owner ++ part
    let label ← liftIO <| findDocString? env field
    labels := labels.push ((label.map labelOf).getD part.toString)
    owner := ((env.find? field).bind (·.type.getForallBody.getAppFn.constName?)).getD .anonymous
  return { path, label := "の".intercalate labels.toList }

private def withoutPlace (t : Term) : Term :=
  ⟨t.raw.rewriteBottomUp (·.setInfo .none)⟩

private def findStage (i : Ident) : CommandElabM StageInfo := do
  let env ← getEnv
  let candidates := (← getCurrNamespace) ++ i.getId
  let some st := (stages env).find? (·.name == candidates) | throwErrorAt i "`{i.getId}` は `stage` で宣言した段ではない"
  return st

private structure Product where
  type : Expr
  value : Expr
  source : Syntax
  giver : Option Name

private def carries (carried : Expr) : MetaM (Option Expr) := do
  let a ← mkFreshExprMVar (mkSort 1)
  if (← whnfR carried).getAppFn.isConstOf ``Igata.Rand || (← isDefEqGuarded carried (mkApp (mkConst ``Igata.Rand) a)) then return some (← instantiateMVars a) else return none

private def spoken (type : Expr) : MetaM String := do
  let type := ((← carries type).getD type).consumeMData
  if type.getAppFn.isConst && !(← type.getAppArgs.anyM isType) then return type.getAppFn.constName!.getString!
  return (← ppExpr type).pretty.replace "\n" " "

private def Product.join (known : Array Product) (new : Product) : TermElabM (Array Product) := do
  for old in known do
    if ← isDefEqGuarded old.type new.type then throwErrorAt new.source "`{← spoken new.type}` は、もう前にある。段の順が1つに決まるように、別の型にする"
  return known.push new

private def Product.find (at_ : Syntax) (known : Array Product) (type : Expr) : TermElabM (Option Product) := do
  let fitting ← known.filterM fun p => withoutModifyingState <| isDefEqGuarded p.type type
  if fitting.size > 1 then throwErrorAt at_ "`{← spoken type}` に合う物が、前に{fitting.size}つある。1つに決まる型にする"
  let some p := fitting[0]? | return none
  discard <| isDefEqGuarded p.type type
  return some p

private partial def components (type : Expr) : MetaM (Array Expr) := do
  let type ← instantiateMVars type
  if type.isAppOfArity ``Prod 2 then return #[type.appFn!.appArg!] ++ (← components type.appArg!) else return #[type]

private def connect (stages : Array Ident) (expected : Expr) : TermElabM (Expr × Array Handover) := do
  let handovers ← IO.mkRef (#[] : Array Handover)
  let hand (p : Product) (taker : Option Name) : TermElabM Unit := do
    let type ← spoken p.type
    handovers.modify (·.push { giver := p.giver, taker, type })
  let whole ← forallTelescope expected fun inputs result => do
    let carried ← carries result
    let returned ← components (carried.getD result)
    let mut start : Array Product := #[]
    for x in inputs do if (← x.fvarId!.getBinderInfo).isExplicit then start ← Product.join start { type := ← inferType x, value := x, source := ← getRef, giver := none }
    let rec go (left : List Ident) (known : Array Product) (read : Array FVarId) : TermElabM Expr := do
      match left with
      | [] =>
        let parts ← returned.mapM fun t => do
          let some p ← Product.find (← getRef) known t | throwError "`{← spoken t}` を出す段が無い"
          hand p none
          return p.value
        let read := read ++ parts.map (·.fvarId!)
        for p in known do
          unless read.contains p.value.fvarId! do throwErrorAt p.source "`{← spoken p.type}` を、後のどの段も受け取らない"
        let mut out := parts.back!
        for part in parts.pop.reverse do out ← mkAppM ``Prod.mk #[part, out]
        if carried.isSome then mkAppOptM ``Pure.pure #[mkConst ``Igata.Rand, none, none, out] else return out
      | one :: left =>
        let name ← realizeGlobalConstNoOverloadWithInfo one
        let f ← mkConstWithFreshMVarLevels name
        let (args, kinds, type) ← forallMetaTelescope (← inferType f)
        let mut read := read
        for (arg, kind) in args.zip kinds do
          if kind != .default then continue
          let want ← instantiateMVars (← inferType arg)
          let some p ← Product.find one known want | throwErrorAt one "`{one.getId}` は `{← spoken want}` を受け取るが、それより前の段は出していない"
          hand p (some name)
          arg.mvarId!.assign p.value
          read := read.push p.value.fvarId!
        for (arg, kind) in args.zip kinds do
          if kind.isInstImplicit && !(← arg.mvarId!.isAssigned) then arg.mvarId!.assign (← synthInstance (← instantiateMVars (← inferType arg)))
        let call ← instantiateMVars (mkAppN f args)
        let type ← instantiateMVars type
        let made ← carries type
        if made.isSome && carried.isNone then throwErrorAt one "`{one.getId}` は乱数を使うので、流れの結果も `Rand` にする"
        let next (x : Expr) : TermElabM Expr := do
          let rec spread (types : List Expr) (whole : Expr) (known : Array Product) : TermElabM Expr := do
            let keep (value : Expr) := do Product.join known { type := ← inferType value, value, source := one, giver := some name }
            match types with
            | [] | [_] => go left (← keep whole) read
            | type :: types =>
              withLetDecl (← mkFreshUserName `part) type (← mkAppM ``Prod.fst #[whole]) fun part => do
                let known ← keep part
                withLetDecl (← mkFreshUserName `rest) (← inferType (← mkAppM ``Prod.snd #[whole])) (← mkAppM ``Prod.snd #[whole]) fun rest => do
                  mkLetFVars #[part, rest] (← spread types rest known)
          spread (← components (← inferType x)).toList x known
        match made with
        | some made => mkAppM ``Bind.bind #[call, ← withLocalDeclD (.mkSimple one.getId.getString!) made fun x => do mkLambdaFVars #[x] (← next x)]
        | none => withLetDecl (.mkSimple one.getId.getString!) type call fun x => do mkLetFVars #[x] (← next x)
    mkLambdaFVars inputs (← go stages.toList start #[])
  return (whole, ← handovers.get)

elab "flowing% " "[" stages:ident,* "] " : term <= expected => return (← connect stages.getElems expected).1

elab_rules : command
  | `($[$doc:docComment]? stage $name:ident $bs:bracketedBinder* : $gives:term $[$body:declVal]?) => do
    let some label := doc | throwErrorAt name "段の表示名 `/-- … -/` が無い"
    let full := (← getCurrNamespace) ++ name.getId
    let label := labelOf (← getDocStringText label)
    match body with
    | some body =>
      elabCommand (← `(command| $[$doc:docComment]? def $name:ident $bs:bracketedBinder* : $gives $body:declVal))
      unless (← getEnv).contains full do return
      declareAs `stage full
      modifyEnv (stageExt.addEntry · { name := full, label, gathers := none })
    | none =>
      let #[one] := bs | throwErrorAt name "規則を集める段が受け取るのは、1つだけ"
      let `(bracketedBinder| ($_:ident : $takes)) := one | throwErrorAt one "段が受け取る物は `(名前 : 型)` の形で書く"
      elabCommand (← `(command| example (_ : $takes) : $gives := Emits.gather (pure ())))
      if (← get).messages.hasErrors then return
      declareAs `stage full
      modifyEnv (stageExt.addEntry · { name := full, label, gathers := some (withoutPlace takes, withoutPlace gives) })

  | `($[$doc:docComment]? flow $name:ident : $type:term := $stages:ident→*) => do
    let some label := doc | throwErrorAt name "流れの表示名 `/-- … -/` が無い"
    let mut names : Array Name := #[]
    for i in stages.getElems do
      let st ← findStage i
      if names.contains st.name then throwErrorAt i "`{i.getId}` を2回通っている"
      unless (← getEnv).contains st.name do throwErrorAt i "`{i.getId}` の規則がまだ組み立てられていない。`assemble {i.getId}` を書く"
      names := names.push st.name
    elabCommand (← `(command| $[$doc:docComment]? def $name:ident : $type := flowing% [$(stages.getElems),*]))
    let full := (← getCurrNamespace) ++ name.getId
    if (← get).messages.hasErrors || !(← getEnv).contains full then return
    let (_, handovers) ← liftTermElabM do connect stages.getElems (← getConstInfo full).type
    declareAs `flow full
    modifyEnv (flowExt.addEntry · { name := full, label := labelOf (← getDocStringText label), stages := names, handovers })

  | `($[$doc:docComment]? system $n:ident in $goal:ident $[reads $paths,*]? $body:declValSimple) => do
    if doc.isNone then throwErrorAt n "規則の表示名 `/-- … -/` が無い"
    let st ← findStage goal
    let some (takes, gives) := st.gathers | throwErrorAt goal "`{goal.getId}` は中身を直に書いた段なので、規則を足せない"
    if (← getEnv).contains st.name then throwErrorAt n "`assemble {goal.getId}` より後の規則は動かない。前に書く"
    let `(declValSimple| := $value:term) := body | throwErrorAt body "system の本体に where は書けない"
    let paths : Array Ident := match paths with | some ps => ps.getElems | none => #[]
    let own := mkIdentFrom n (goal.getId ++ n.getId)
    let s := mkIdent (← liftMacroM <| Macro.addMacroScope `scene)
    elabCommand (← `(command| $[$doc:docComment]? def $own:ident ($s : @& $takes) : Emits $gives Unit := readingOnly% [$paths,*] $s ($value)))
    let some info := (← getEnv).find? (st.name ++ n.getId) | return
    let some struct := sceneOf info.type | return
    let reads ← paths.mapM (readingOf struct ·.getId)
    declareAs `system (st.name ++ n.getId)
    modifyEnv (systemExt.addEntry · { goal := st.name, name := st.name ++ n.getId, reads })

  | `(assemble $goal:ident) => do
    let st ← findStage goal
    let some (takes, gives) := st.gathers | throwErrorAt goal "`{goal.getId}` は中身を直に書いた段なので、組み立てない"
    let s := mkIdent (← liftMacroM <| Macro.addMacroScope `scene)
    let mine := (systems (← getEnv)).filter (·.goal == st.name)
    if mine.isEmpty then throwErrorAt goal "`{goal.getId}` に規則が無い"
    let runs ← mine.mapM fun x => `(Lean.Parser.Term.doSeqItem| $(mkIdent (`_root_ ++ x.name)):ident $s)
    elabCommand (← `(command| def $goal:ident ($s : @& $takes) : $gives := Emits.gather (do $runs*)))
    if (← getEnv).contains st.name then addDocStringCore st.name st.label
end Igata.Model
