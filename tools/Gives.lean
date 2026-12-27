import Lean
import Igata
open Lean Meta

namespace Gives

structure Chosen where
  name : Name
  value : Option Nat
deriving BEq, Inhabited

structure Gift where
  maker : Option Name
  parts : Array (Option (Array Chosen))
deriving BEq, Inhabited

inductive Origin
  | known (chosen : Array Chosen)
  | anyElement
  | handed

def Origin.or : Origin → Origin → Origin
  | .handed, _ | _, .handed => .handed
  | .anyElement, _ | _, .anyElement => .anyElement
  | .known as, .known bs =>
    let both := as.map fun a => { a with value := if bs.contains a then a.value else none }
    .known (both ++ (bs.filter fun b => !as.any (·.name == b.name)).map ({ · with value := none }))

def inGame (env : Environment) (n : Name) : Bool := (env.getModuleIdxFor? n).isNone && env.contains n

private def partNames : Expr → Array Name
  | .app (.app (.const ``Prod _) a) b => partNames a ++ partNames b
  | item => item.getAppFn.constName?.toArray

private def headOf (e : Expr) : MetaM (Option Name) := return (← whnfR (← inferType e)).getAppFn.constName?

private def element : Name := `Gives.element

private partial def visit (e : Expr) (see : Expr → MetaM Unit) : MetaM Unit := do
  match e with
  | .lam n t b i => withLocalDecl n i t fun x => visit (b.instantiate1 x) see
  | .letE n t v b _ => visit v see; withLetDecl n t v fun x => visit (b.instantiate1 x) see
  | .mdata _ e | .proj _ _ e => visit e see
  | .app .. =>
    if (← isProof e) || (← isTypeFormer e) then return
    see e
    e.withApp fun f args => do
      if f.isLambda then visit f see
      if let (true, some (.lam _ t b i)) := (f.isConstOf ``ForIn.forIn, args.back?) then
        args.pop.forM (visit · see)
        visit (.lam element t b i) see
      else args.forM (visit · see)
  | _ => return

private def usualValue? (struct field : Name) (params fields : Array Expr) : MetaM (Option Expr) := do
  let env ← getEnv
  let some usual := getEffectiveDefaultFnForField? env struct field | return none
  let given (n : Name) : MetaM (Option Expr) := return ((getStructureFields env struct).findIdx? (· == n)).bind (fields[·]?)
  return (← instantiateStructDefaultValueFn? usual none params given).map (·.2)

private def numeral? (e : Expr) : MetaM (Option Nat) := do
  if (← whnfR (← inferType e)).isConstOf ``Nat then return (← evalNat e) else return none

private def fieldOf? (e : Expr) : MetaM (Option (Name × Name)) := do
  let env ← getEnv
  match e with
  | .proj struct k _ => return (getStructureFields env struct)[k]?.map (struct, ·)
  | _ =>
    let some f := e.getAppFn.constName? | return none
    let some info := env.getProjectionFnInfo? f | return none
    if info.fromClass || e.getAppNumArgs != info.numParams + 1 then return none
    return some (info.ctorName.getPrefix, .mkSimple f.getString!)

private def bodies (env : Environment) : Array (Name × Expr) :=
  env.constants.map₂.foldl (init := #[]) fun all n c => match c with
    | .defnInfo d => if (env.getModuleIdxFor? n).isNone then all.push (n, d.value) else all
    | _ => all

mutual
private partial def origin (part : Name) (e : Expr) (opened : NameSet) : MetaM Origin := do
  let env ← getEnv
  let e ← whnfCore e.consumeMData
  if let .letE n t v b _ := e then return ← withLetDecl n t v fun x => origin part (b.instantiate1 x) opened
  if let .fvar x := e then
    let some v ← x.getValue? | return if (← x.getUserName) == element then .anyElement else .handed
    return ← origin part v opened
  let args := e.getAppArgs
  let some f := e.getAppFn.constName? | match ← fieldOf? e with
    | some (struct, field) => return ← storedIn part struct field opened
    | none => return .handed
  if let some (.ctorInfo c) := env.find? f then
    if c.induct != part then return .handed
    unless isStructure env part do return .known #[{ name := f, value := none }]
    let (params, fields) := (args.extract 0 c.numParams, args.extract c.numParams args.size)
    let copiedFromHanded ← IO.mkRef false
    let withoutUnset (value : Expr) : MetaM Expr := Meta.transform value (pre := fun e => do
      let some (struct, field) ← fieldOf? e | return .continue
      unless struct == part do return .continue
      let source := match e with | .proj _ _ source => source | _ => e.appArg!
      match ← origin part source opened with
      | .handed | .anyElement => copiedFromHanded.set true; return .done e
      | .known chosen =>
        let some one := chosen.find? (·.name == part ++ field) | return .done ((← usualValue? part field params fields).getD e)
        return .done ((one.value.map mkNatLit).getD e))
    let given ← (getStructureFields env part).zip fields |>.filterMapM fun (field, value) => do
      if ← isProof value then return none
      let value ← withoutUnset value
      if let some usual ← usualValue? part field params fields then if ← isDefEq value usual then return none
      return some { name := part ++ field, value := ← numeral? value }
    return if ← copiedFromHanded.get then .handed else .known given
  if e.isIte || e.isDIte then
    let branch (way : Expr) : MetaM Origin := lambdaTelescope way fun _ body => origin part body opened
    return (← branch args[3]!).or (← branch args[4]!)
  if let some m ← matchMatcherApp? e then
    let ways ← m.alts.mapM fun alt => lambdaTelescope alt fun _ body => origin part body opened
    let some first := ways[0]? | return .handed
    return ways.foldl (start := 1) (init := first) Origin.or
  if let some (struct, field) ← fieldOf? e then return ← storedIn part struct field opened
  if !inGame env f || opened.contains f then return .handed
  let some body ← unfoldDefinition? e | return .handed
  lambdaTelescope body fun _ body => origin part body (opened.insert f)

private partial def storedIn (part struct field : Name) (opened : NameSet) : MetaM Origin := do
  let env ← getEnv
  let key := struct ++ field
  unless inGame env struct && !opened.contains key do return .handed
  let some index := (getStructureFields env struct).findIdx? (· == field) | return .handed
  let ctor := getStructureCtor env struct
  let found ← IO.mkRef (none : Option Origin)
  for (n, body) in bodies env do
    if ctor.name.isPrefixOf n || !body.getUsedConstants.contains ctor.name then continue
    visit body fun e => do
      unless e.isAppOfArity ctor.name (ctor.numParams + ctor.numFields) do return
      let value := e.getArg! (ctor.numParams + index)
      if (← fieldOf? value) == some (struct, field) then return
      let one ← origin part value (opened.insert key)
      found.modify fun before => some ((before.map (·.or one)).getD one)
  return (← found.get).getD .handed
end

private partial def giftsIn (parts : Array Name) (body : Expr) (opened : NameSet := {}) : MetaM (Array (Array Origin)) := do
  let env ← getEnv
  let found ← IO.mkRef #[]
  let unread := parts.map fun _ => Origin.handed
  visit body fun e => do
    let some f := e.getAppFn.constName? | return
    let emits := (← headOf e) == some ``Igata.Emits
    if emits && inGame env f && !isMatcherCore env f then
      let inner ← if opened.contains f then pure #[unread] else match ← unfoldDefinition? e with
        | some body => giftsIn parts body (opened.insert f)
        | none => pure #[unread]
      found.modify (· ++ inner)
      return
    unless f == ``Prod.mk || f == ``Igata.emit do return
    let args ← e.getAppArgs.filterM fun a => return !(← isType a)
    let heads ← args.mapM headOf
    let given := parts.filterMap fun p => (heads.findIdx? (· == some p)).map (args[·]!)
    if given.size == parts.size then
      let origins ← (parts.zip given).mapM fun (p, a) => origin p a {}
      found.modify (·.push origins)
    else if f == ``Igata.emit && !(← whnfCore e.appArg!).isAppOf ``Prod.mk then found.modify (·.push unread)
  found.get

private def everyChoice (env : Environment) (part : Name) : Option (Array Chosen) :=
  match env.find? part with
  | some (.inductInfo i) => if isStructure env part || !inGame env part then none else some (i.ctors.toArray.map ({ name := ·, value := none }))
  | _ => none

private def settle (env : Environment) (parts : Array Name) (origins : Array Origin) : Array (Option (Array Chosen)) :=
  (parts.zip origins).map fun (part, origin) => match origin with
    | .known chosen => some chosen
    | .anyElement => everyChoice env part
    | .handed => none

private partial def reached (env : Environment) (todo : List Name) (seen : NameSet) (found : Array Name) : Array Name :=
  match todo with
  | [] => found
  | n :: todo =>
    if seen.contains n || !inGame env n then reached env todo seen found else
    let uses := match env.find? n with | some (.defnInfo d) => d.value.getUsedConstants.toList | _ => []
    reached env (uses ++ todo) (seen.insert n) (found.push n)

private def before (env : Environment) (goal : Name) : List Name :=
  (Igata.Model.flows env).toList.flatMap fun f => if f.stages.contains goal then f.stages.toList.takeWhile (· != goal) else []

private def readsWhole (parts : Array Name) (rule : Expr) : Bool := Id.run do
  let mut reading := rule.getLambdaBody.getAppFn
  while reading.isLambda do
    if parts.all reading.bindingDomain!.getUsedConstants.contains then return true
    reading := reading.bindingBody!
  return false

private def itemParts (goal : Name) : MetaM (Array Name) := do
  forallTelescope (← getConstInfo goal).type fun _ out => do
    let item ← mkFreshExprMVar (mkSort 1)
    let _ ← synthInstance (← mkAppM ``Igata.Gathers #[out, item])
    return partNames (← instantiateMVars item)

private def unique (gifts : Array Gift) : Array Gift := gifts.foldl (init := #[]) fun all g => if all.contains g then all else all.push g

def giftsOf (rule : Igata.Model.SystemInfo) : MetaM (Array Gift) := do
  let env ← getEnv
  let parts ← itemParts rule.goal
  let written (n : Name) : MetaM (Array (Array Origin)) := do
    let some (.defnInfo d) := env.find? n | return #[]
    giftsIn parts d.value
  let gift (maker : Option Name) (origins : Array Origin) : Gift := { maker, parts := settle env parts origins }
  let passesOn := ((env.find? rule.name).bind (·.value?)).any (readsWhole parts)
  let (handed, made) := (← written rule.name).partition fun origins => passesOn && origins.all (· matches .handed)
  let (handed, made) := (handed.map (gift none), made.map (gift none))
  if handed.isEmpty then return unique made
  let makers := reached env (before env rule.goal) {} #[]
  let passed ← makers.flatMapM fun maker => return (← written maker).map (gift (some maker))
  return unique (made ++ if passed.isEmpty then handed else passed)
end Gives
