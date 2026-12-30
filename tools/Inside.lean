import Lean
import Igata
open Lean Elab Compiler.LCNF

elab "hidden% " m:ident n:ident : term => return mkConst (mkPrivateNameCore m.getId n.getId)

namespace Inside

abbrev Extension := PersistentEnvExtension EnvExtensionEntry EnvExtensionEntry EnvExtensionState
instance : Inhabited EnvExtensionState := ⟨unsafe unsafeCast ()⟩

abbrev Scoped := ScopedEnvExtension EnvExtensionEntry EnvExtensionEntry EnvExtensionState
abbrev ScopedState := ScopedEnvExtension.StateStack EnvExtensionEntry EnvExtensionEntry EnvExtensionState

inductive Carry | entries | scoped (ext : Scoped) | structures
structure Plan where
  raw : Array (EnvExtension EnvExtensionState)
  carry : Array (Extension × Carry)
  strange : Array Extension

def listed : List Name := [`Lean.aliasExtension, `Lean.classExtension, `Lean.Meta.Match.Extension.extension, `Lean.Meta.defaultInstanceExtension,
  `Igata.Model.traitExt, `Igata.Model.holderExt, `Igata.Model.machineExt, `Igata.Model.stageExt, `Igata.Model.systemExt, `Igata.Model.flowExt, `Igata.Model.knobExt, `Igata.Model.tuningExt, `Igata.Model.roleExt, `Igata.Model.themeExt, `Igata.Model.pictureExt]

def overwriting : List Name := [`Lean.IR.declMapExt, `Lean.Compiler.LCNF.UnreachableBranches.functionSummariesExt, `Lean.Compiler.LCNF.specExtension]

def parametric : List (ParametricAttribute Name) :=
  [exportAttr, Compiler.implementedByAttr, unsafe unsafeCast (hidden% Lean.Meta.MethodSpecs Lean.methodSpecsAttr)]

def mkPlan : IO Plan := do
  let raw := (← (hidden% Lean.Environment Lean.EnvExtension.envExtensionsRef).get).filter fun e => e.replay?.isSome && !overwriting.contains (privateToUserName e.name)
  let sc ← scopedEnvExtensionsRef.get
  let carry := (← persistentEnvExtensionsRef.get).filterMap fun p =>
    if overwriting.contains (privateToUserName p.name) then some (p, .entries)
    else if p.toEnvExtension.replay?.isSome then none
    else if let some s := sc.find? (·.ext.name == p.name) then some (p, .scoped s)
    else if listed.contains p.name then some (p, .entries)
    else if privateToUserName p.name == `Lean.structureExt then some (p, .structures)
    else none
  let strange := (← persistentEnvExtensionsRef.get).filter fun p =>
    p.toEnvExtension.replay?.isNone && !carry.any (·.1.name == p.name) && !parametric.any (·.ext.name == p.name) && privateToUserName p.name != `Lean.namespacesExt
  return { raw, carry, strange }

unsafe def same (a b : EnvExtensionState) : Bool := ptrAddrUnsafe a == ptrAddrUnsafe b

def newOf (new old : List α) : List α := (new.take (new.length - old.length)).reverse

unsafe def strangers (plan : Plan) (old new : Environment) : Array Name :=
  plan.strange.filterMap fun p =>
    if same (p.getState (asyncMode := .local) old) (p.getState (asyncMode := .local) new) then none else some p.name

structure Delta where
  exts : Array (Environment → Environment) := #[]
  added : Array ConstantInfo := #[]
  names : List Name := []
  source : Option Environment := none
  gone : Array Name := #[]
  goneAliases : Array (Name × Name) := #[]

unsafe def newScopedEntries (ext : Scoped) (env : Environment) (old new : ScopedState) : IO (List (ScopedEnvExtension.Entry EnvExtensionEntry)) := do
  let state := (new.stateStack.head?.map (·.state)).getD default
  let revive (a : EnvExtensionEntry) : IO EnvExtensionEntry := (ext.descr.ofOLeanEntry state a).run { env, opts := {} }
  (newOf new.newEntries old.newEntries).mapM fun
    | .global a => return .global (← revive a)
    | .scoped ns a => return .scoped ns (← revive a)

unsafe def deltaOf (plan : Plan) (old new : Environment) (added : Array ConstantInfo) : IO Delta := do
  let names := added.toList.map (·.name)
  let mut exts : Array (Environment → Environment) := #[]
  for e in plan.raw do
    let a := e.getState (asyncMode := .local) old; let b := e.getState (asyncMode := .local) new
    if same a b then continue
    if let some f := e.replay? then exts := exts.push fun dest => e.modifyState (asyncMode := .local) (log := .unlogged) dest (f a b names)
  for (p, how) in plan.carry do
    let a := p.getState (asyncMode := .local) old; let b := p.getState (asyncMode := .local) new
    if same a b then continue
    let es : List EnvExtensionEntry ← match how with
      | .entries => pure (newOf (unsafeCast b : List EnvExtensionEntry × Unit).1 (unsafeCast a : List EnvExtensionEntry × Unit).1)
      | .scoped ext => do pure (unsafeCast (← newScopedEntries ext new (unsafeCast a) (unsafeCast b)))
      | .structures => pure <| names.filterMap fun n => (getStructureInfo? new n).map unsafeCast
    unless es.isEmpty do exts := exts.push fun dest => es.foldl (fun dest e => p.modifyState (asyncMode := .local) (log := .unlogged) dest (p.addEntryFn · e)) dest
  for a in parametric do
    let given := (a.ext.getState (asyncMode := .local) new).2
    let had := (a.ext.getState (asyncMode := .local) old).2
    let changed := given.foldl (init := #[]) fun out n v => if had.contains n then out else out.push (n, v)
    unless changed.isEmpty do exts := exts.push fun dest => changed.foldl (fun dest e => a.ext.modifyState (asyncMode := .local) (log := .unlogged) dest fun (l, m) => (e.1 :: l.erase e.1, m.insert e.1 e.2)) dest
  let known := ((hidden% Lean.Namespace Lean.namespacesExt).getState old).map₂
  let spaces := ((hidden% Lean.Namespace Lean.namespacesExt).getState new).map₂.foldl (init := #[]) fun out n _ => if known.contains n then out else out.push n
  unless spaces.isEmpty do exts := exts.push fun dest => spaces.foldl (·.registerNamespace ·) dest
  return { exts, added, names, source := some new }

def withConstants (env : Kernel.Environment) (constants : ConstMap) : Kernel.Environment :=
  (hidden% Lean.Environment Lean.Kernel.Environment.mk) constants env.quotInit env.diagnostics env.importedExtraConsts
    ((hidden% Lean.Environment Lean.Kernel.Environment.extensions) env) ((hidden% Lean.Environment Lean.Kernel.Environment.irBaseExts) env) ((hidden% Lean.Environment Lean.Kernel.Environment.extGens) env) env.trackedGen env.header

def kernelOf (env : Environment) : Kernel.Environment :=
  withConstants ((hidden% Lean.Environment Lean.VisibilityMap.private) ((hidden% Lean.Environment Lean.Environment.base) env)) env.checked.get.constants

def withConstant (env : Kernel.Environment) (c : ConstantInfo) : Kernel.Environment := (hidden% Lean.Environment Lean.Kernel.Environment.add) env c

def without (env : Kernel.Environment) (gone : Array Name) : Kernel.Environment :=
  if gone.isEmpty then env else withConstants env { env.constants with map₂ := gone.foldl (·.erase ·) env.constants.map₂ }

def locals (env : Environment) : PersistentHashMap Name ConstantInfo := (kernelOf env).constants.map₂

def dressed (env : Environment) (k : Kernel.Environment) (sources : List (Environment × List Name)) : Environment :=
  let ctxs := sources.foldl (fun m (e, ns) =>
    let from_ := (hidden% Lean.Environment Lean.Environment.localRealizationCtxMap) e
    ns.foldl (fun m n => match from_.find? n with | some c => m.insert n c | none => m) m) ((hidden% Lean.Environment Lean.Environment.localRealizationCtxMap) env)
  (hidden% Lean.Environment Lean.Environment.mk) ((hidden% Lean.Environment Lean.VisibilityMap.mk) k k) ((hidden% Lean.Environment Lean.Environment.serverBaseExts) env) (.pure k) default none
    ((hidden% Lean.Environment Lean.Environment.importRealizationCtx?) env) ctxs (.pure {}) false false none {} 0 {} 0

def fresh (env : Environment) (main : Name) : Environment :=
  let env := env.setMainModule main
  let env := impureExt.setState env {}
  let env := declOrderExt.setState env ([], {})
  let env := closedTermCacheExt.setState env {}
  let env := auxDeclCacheExt.setState env default
  let env := SimplePersistentEnvExtension.setState (hidden% Lean.Compiler.LCNF.Specialize Lean.Compiler.LCNF.Specialize.specCacheExt) env {}
  (hidden% Lean.Compiler.LCNF.SimpleGroundExpr Lean.Compiler.LCNF.simpleGroundDeclExt).setState env {}

def withoutAliases (env : Environment) (gone : Array (Name × Name)) : Environment :=
  if gone.isEmpty then env else
    let s := aliasExtension.getState env
    let drop (m : PHashMap Name (List Name)) : Name × Name → PHashMap Name (List Name) := fun (short, full) =>
      let rest := ((m.find? short).getD []).filter (· != full)
      if rest.isEmpty then m.erase short else m.insert short rest
    aliasExtension.setState env { s with map₂ := gone.foldl drop s.map₂ }

def graft (env : Environment) (deltas : Array Delta) : Environment := Id.run do
  if deltas.isEmpty then return env
  let alive := deltas.foldl (fun (s : NameSet) d => d.names.foldl (·.insert ·) s) {}
  let forget (env : Environment) (a : ParametricAttribute Name) (names : List Name) : Environment :=
    let (l, m) := a.ext.getState (asyncMode := .local) env
    let stale := names.filter m.contains
    if stale.isEmpty then env else a.ext.setState env (stale.foldl (·.erase ·) l, stale.foldl (·.erase ·) m)
  let mut env := deltas.foldl (fun env d => parametric.foldl (forget · · (d.names ++ d.gone.toList)) env) env
  env := withoutAliases env (deltas.flatMap (·.goneAliases))
  for d in deltas do env := d.exts.foldl (fun env f => f env) env
  let k := without (kernelOf env) ((deltas.flatMap (·.gone)).filter (!alive.contains ·))
  let k := deltas.foldl (fun k d => d.added.foldl withConstant k) k
  return dressed env k (deltas.toList.filterMap fun d => d.source.map (·, d.names))

def ambient : List Name := [`Lean.classExtension, `Lean.Meta.defaultInstanceExtension]

unsafe def offers (plan : Plan) (old new : Environment) : Array Nat :=
  plan.carry.filterMap fun (p, how) =>
    let a := p.getState (asyncMode := .local) old; let b := p.getState (asyncMode := .local) new
    let grown (f : EnvExtensionState → Nat) : Nat := if same a b then 0 else f b - f a
    match how with
    | .scoped _ => some (grown fun s => (unsafeCast s : ScopedState).newEntries.length)
    | .entries => if ambient.contains p.name then some (grown fun s => (unsafeCast s : List EnvExtensionEntry × Unit).1.length) else none
    | .structures => none

def newAliases (old new : Environment) : Array (Name × Name) :=
  let a := (aliasExtension.getState old).map₂
  (aliasExtension.getState new).map₂.foldl (init := #[]) fun out short all =>
    let known := (a.find? short).getD []
    out ++ ((all.filter (!known.contains ·)).map (short, ·)).toArray

def passesKernel (env : Kernel.Environment) (heartbeats : Nat) (cs : Array ConstantInfo) : Bool :=
  cs.all fun c => match c with
    | .defnInfo _ | .thmInfo _ | .opaqueInfo _ => match c.value? (allowOpaque := true) with
      | some value =>
        let again : Declaration := .defnDecl { name := `Inside.again, levelParams := c.levelParams, type := c.type, value, hints := .opaque, safety := if c.isUnsafe then .unsafe else if c.isPartial then .partial else .safe }
        match Kernel.Environment.addDeclCore env heartbeats.toUSize 10000 again none with | .ok _ => true | .error _ => false
      | none => true
    | _ => true

def emitPart (part : Name) (env : Environment) (decls : Array Name) : IO String :=
  return (← (emitCForDecls part decls).toIO { fileName := "", fileMap := default } { env }).1

def generated (env : Environment) : List (Name × Decl .impure) := (impureExt.getState env).toList

end Inside
