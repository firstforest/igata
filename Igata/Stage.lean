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
  label : Option String
  takes : Term
  gives : Term
deriving Inhabited

structure SystemInfo where
  goal : Name
  name : Name
  reads : Array Reading
deriving Inhabited, Repr

initialize stageExt : SimplePersistentEnvExtension StageInfo (Array StageInfo) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

initialize systemExt : SimplePersistentEnvExtension SystemInfo (Array SystemInfo) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

def stages (env : Environment) : Array StageInfo := stageExt.getState env
def systems (env : Environment) : Array SystemInfo := systemExt.getState env

syntax (docComment)? "stage " ident " : " term : command
syntax (docComment)? "system " ident " in " ident (&" reads " sepBy1(ident, ", "))? Lean.Parser.Command.declValSimple : command
syntax "assemble " ident : command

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
    labels := labels.push ((label.map (·.trimAscii.toString)).getD part.toString)
    owner := ((env.find? field).bind (·.type.getForallBody.getAppFn.constName?)).getD .anonymous
  return { path, label := "の".intercalate labels.toList }

private def withoutPlace (t : Term) : Term :=
  ⟨t.raw.rewriteBottomUp (·.setInfo .none)⟩

private def findStage (i : Ident) : CommandElabM StageInfo := do
  let env ← getEnv
  let candidates := (← getCurrNamespace) ++ i.getId
  let some st := (stages env).find? (·.name == candidates) | throwErrorAt i "`{i.getId}` は `stage` で宣言した段ではない"
  return st

elab_rules : command
  | `($[$doc:docComment]? stage $name:ident : $type:term) => do
    if doc.isNone then throwErrorAt name "段の表示名 `/-- … -/` が無い"
    let `($takes:term → $gives:term) := type | throwErrorAt type "段の型は「受け取る物 → 出す物」の形で書く"
    elabCommand (← `(command| example (_ : $takes) : $gives := Emits.gather (pure ())))
    if (← get).messages.hasErrors then return
    let label ← doc.mapM fun d => return (← getDocStringText d).trimAscii.toString
    modifyEnv (stageExt.addEntry · { name := (← getCurrNamespace) ++ name.getId, label, takes := withoutPlace takes, gives := withoutPlace gives })

  | `($[$doc:docComment]? system $n:ident in $goal:ident $[reads $paths,*]? $body:declValSimple) => do
    if doc.isNone then throwErrorAt n "規則の表示名 `/-- … -/` が無い"
    let st ← findStage goal
    if (← getEnv).contains st.name then throwErrorAt n "`assemble {goal.getId}` より後の規則は動かない。前に書く"
    let `(declValSimple| := $value:term) := body | throwErrorAt body "system の本体に where は書けない"
    let paths : Array Ident := match paths with | some ps => ps.getElems | none => #[]
    let own := mkIdentFrom n (goal.getId ++ n.getId)
    let s := mkIdent (← liftMacroM <| Macro.addMacroScope `scene)
    elabCommand (← `(command| $[$doc:docComment]? def $own:ident ($s : @& $st.takes) : Emits $st.gives Unit := readingOnly% [$paths,*] $s ($value)))
    let some info := (← getEnv).find? (st.name ++ n.getId) | return
    let some struct := sceneOf info.type | return
    let reads ← paths.mapM (readingOf struct ·.getId)
    modifyEnv (systemExt.addEntry · { goal := st.name, name := st.name ++ n.getId, reads })

  | `(assemble $goal:ident) => do
    let st ← findStage goal
    let s := mkIdent (← liftMacroM <| Macro.addMacroScope `scene)
    let mine := (systems (← getEnv)).filter (·.goal == st.name)
    if mine.isEmpty then throwErrorAt goal "`{goal.getId}` に規則が無い"
    let runs ← mine.mapM fun x => `(Lean.Parser.Term.doSeqItem| $(mkIdent (`_root_ ++ x.name)):ident $s)
    elabCommand (← `(command| def $goal:ident ($s : @& $st.takes) : $st.gives := Emits.gather (do $runs*)))
    if let some label := st.label then if (← getEnv).contains st.name then addDocStringCore st.name label
end Igata.Model
