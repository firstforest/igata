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
  | handed

def Origin.or : Origin → Origin → Origin
  | .handed, _ | _, .handed => .handed
  | .known as, .known bs =>
    let both := as.map fun a => { a with value := if bs.contains a then a.value else none }
    .known (both ++ (bs.filter fun b => !as.any (·.name == b.name)).map ({ · with value := none }))

def inGame (env : Environment) (n : Name) : Bool := (env.getModuleIdxFor? n).isNone && env.contains n

private def partNames : Expr → Array Name
  | .app (.app (.const ``Prod _) a) b => partNames a ++ partNames b
  | item => item.getAppFn.constName?.toArray

private def headOf (e : Expr) : MetaM (Option Name) := return (← whnfR (← inferType e)).getAppFn.constName?

def unread : Array Gift := #[{ maker := none, parts := #[none] }]

private abbrev Elements := IO.Ref (FVarIdMap Expr)
private abbrev Tracing := ReaderT Elements MetaM

private partial def reached (env : Environment) (todo : List Name) (seen : NameSet) (found : Array Name) : Array Name :=
  match todo with
  | [] => found
  | n :: todo =>
    if seen.contains n || !inGame env n then reached env todo seen found else
    let uses := match env.find? n with | some (.defnInfo d) => d.value.getUsedConstants.toList | _ => []
    reached env (uses ++ todo) (seen.insert n) (found.push n)

private partial def visit (e : Expr) (see : Expr → Tracing Unit) : Tracing Unit := do
  match e with
  | .lam n t b i => withLocalDecl n i t fun x => visit (b.instantiate1 x) see
  | .letE n t v b _ => visit v see; withLetDecl n t v fun x => visit (b.instantiate1 x) see
  | .mdata _ e | .proj _ _ e => visit e see
  | .app .. =>
    if (← isProof e) || (← isTypeFormer e) then return
    see e
    e.withApp fun f args => do
      if f.isLambda then visit f see
      if let (true, some (.lam n t b i)) := (f.isConstOf ``ForIn.forIn, args.back?) then
        args.pop.forM (visit · see)
        let collection := args[args.size - 3]!
        withLocalDecl n i t fun x => do
          (← read).modify (·.insert x.fvarId! collection)
          visit (b.instantiate1 x) see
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

private def elementOrigin (part : Name) (x : FVarId) : Tracing Origin := do
  let env ← getEnv
  let some collection := (← (← read).get).get? x | return .handed
  if isStructure env part || !inGame env part then return .handed
  for y in (collectFVars {} collection).fvarIds do
    if (← y.getType).getUsedConstants.contains part then return .handed
  let kinds := (reached env collection.getUsedConstants.toList {} #[]).filter fun n => match env.find? n with
    | some (.ctorInfo c) => c.induct == part
    | _ => false
  return if kinds.isEmpty then .handed else .known (kinds.qsort Name.lt |>.map ({ name := ·, value := none }))

mutual
private partial def origin (part : Name) (e : Expr) (opened : NameSet) : Tracing Origin := do
  let env ← getEnv
  let e ← whnfCore e.consumeMData
  if let .letE n t v b _ := e then return ← withLetDecl n t v fun x => origin part (b.instantiate1 x) opened
  if let .fvar x := e then
    let some v ← x.getValue? | return ← elementOrigin part x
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
    let withoutUnset (value : Expr) : Tracing Expr := Meta.transform value (pre := fun e => do
      let some (struct, field) ← fieldOf? e | return .continue
      unless struct == part do return .continue
      let source := match e with | .proj _ _ source => source | _ => e.appArg!
      match ← origin part source opened with
      | .handed => copiedFromHanded.set true; return .done e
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
    let branch (way : Expr) : Tracing Origin := lambdaTelescope way fun _ body => origin part body opened
    return (← branch args[3]!).or (← branch args[4]!)
  if let some m ← matchMatcherApp? e then
    let ways ← m.alts.mapM fun alt => lambdaTelescope alt fun _ body => origin part body opened
    let some first := ways[0]? | return .handed
    return ways.foldl (start := 1) (init := first) Origin.or
  if let some (struct, field) ← fieldOf? e then return ← storedIn part struct field opened
  if !inGame env f || opened.contains f then return .handed
  let some body ← unfoldDefinition? e | return .handed
  lambdaTelescope body fun _ body => origin part body (opened.insert f)

private partial def storedIn (part struct field : Name) (opened : NameSet) : Tracing Origin := do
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

private partial def piecesOf (e : Expr) : Array Expr :=
  if e.isAppOfArity ``Prod.mk 4 then piecesOf (e.getArg! 2) ++ piecesOf (e.getArg! 3) else #[e]

private partial def giftsIn (parts : Array Name) (body : Expr) (opened : NameSet := {}) : Tracing (Array (Array Origin)) := do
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
    if let (#[part], some (.ctorInfo c)) := (parts, env.find? f) then
      if c.induct == part && isStructure env part then found.modify (·.push #[← origin part e {}])
    unless f == ``Prod.mk || f == ``Igata.emit do return
    let args ← (if f == ``Prod.mk then piecesOf e else e.getAppArgs).filterM fun a => return !(← isType a)
    let heads ← args.mapM (liftM <| headOf ·)
    let given := (parts.foldl (init := ((#[] : Array Expr), args.zip heads)) fun (given, left) p =>
      match left.findIdx? (·.2 == some p) with
      | some k => (given.push left[k]!.1, left.extract 0 k ++ left.extract (k + 1) left.size)
      | none => (given, left)).1
    if given.size == parts.size then
      let origins ← (parts.zip given).mapM fun (p, a) => origin p a {}
      found.modify (·.push origins)
    else if f == ``Igata.emit && !(← whnfCore e.appArg!).isAppOf ``Prod.mk then found.modify (·.push unread)
  found.get

private def settle (origins : Array Origin) : Array (Option (Array Chosen)) :=
  origins.map fun | .known chosen => some chosen | .handed => none

private def before (env : Environment) (goal : Name) : List Name :=
  (Igata.Model.flows env).toList.flatMap fun f => if f.stages.contains goal then f.stages.toList.takeWhile (· != goal) else []

private structure Source where
  names : Array Name := #[]
  gifts : Array (Array Origin) := #[]
deriving Inhabited

private def Source.and (a b : Source) : Source := { names := a.names ++ b.names, gifts := a.gifts ++ b.gifts }

private def sourceOf (parts : Array Name) (e : Expr) (known : FVarIdMap Source) : Tracing Source := do
  let env ← getEnv
  let whole (type : Expr) : Bool := parts.all type.getUsedConstants.contains
  let unread : Source := { gifts := #[parts.map fun _ => .handed] }
  let names := e.getUsedConstants
  let own : Source := { names, gifts := ← giftsIn parts e }
  let stored := names.any fun n => (env.getProjectionFnInfo? n).isSome && (env.find? n).any (whole ·.type.getForallBody)
  (collectFVars {} e).fvarIds.foldlM (init := if stored then own.and unread else own) fun all x => do
    if let some source := known.get? x then return all.and source
    return if whole (← x.getType) then all.and unread else all

private partial def filling (parts : Array Name) (ctor : ConstructorVal) (index : Nat) (e : Expr) (known : FVarIdMap Source) : Tracing Source := do
  match e with
  | .lam n t b i => withLocalDecl n i t fun x => filling parts ctor index (b.instantiate1 x) known
  | .letE n t v b _ =>
    let source ← sourceOf parts v known
    withLetDecl n t v fun x => filling parts ctor index (b.instantiate1 x) (known.insert x.fvarId! source)
  | .mdata _ e | .proj _ _ e => filling parts ctor index e known
  | .app .. =>
    if (← isProof e) || (← isTypeFormer e) then return {}
    if e.isAppOfArity ctor.name (ctor.numParams + ctor.numFields) then return ← sourceOf parts (e.getArg! (ctor.numParams + index)) known
    if let some m ← matchMatcherApp? e then
      let source ← m.discrs.foldlM (init := {}) fun all d => return all.and (← sourceOf parts d known)
      let ways ← m.alts.mapM fun alt => lambdaTelescope alt fun xs body =>
        filling parts ctor index body (xs.foldl (init := known) fun known x => known.insert x.fvarId! source)
      return ways.foldl Source.and {}
    let (f, args) := (e.getAppFn, e.getAppArgs)
    (#[f] ++ args).foldlM (init := {}) fun all a => return all.and (← filling parts ctor index a known)
  | _ => return {}

private def wholeReads (parts : Array Name) (rule : Igata.Model.SystemInfo) (body : Expr) : Array (Name × Name) := Id.run do
  let mut inner := body
  let mut scene := Name.anonymous
  while inner.isLambda do
    scene := inner.bindingDomain!.consumeMData.getAppFn.constName?.getD scene
    inner := inner.bindingBody!
  let mut reading := inner.getAppFn
  let mut found := #[]
  for read in rule.reads do
    unless reading.isLambda do return found
    if parts.all reading.bindingDomain!.getUsedConstants.contains then found := found.push (scene, read.path.getRoot)
    reading := reading.bindingBody!
  return found

private def itemParts (goal : Name) : MetaM (Array Name) := do
  forallTelescope (← getConstInfo goal).type fun _ out => do
    let item ← mkFreshExprMVar (mkSort 1)
    let _ ← synthInstance (← mkAppM ``Igata.Gathers #[out, item])
    return partNames (← instantiateMVars item)

private def unique (gifts : Array Gift) : Array Gift := gifts.foldl (init := #[]) fun all g => if all.contains g then all else all.push g

private def makersOf (parts : Array Name) (goal scene read : Name) : Tracing (Array (Name × Source)) := do
  let env ← getEnv
  let some index := (getStructureFields env scene).findIdx? (· == read) | return #[(scene ++ read, { names := #[scene ++ read] })]
  (before env goal).toArray.mapM fun step => do
    let some (.defnInfo d) := env.find? step | return (step, {})
    return (step, ← filling parts (getStructureCtor env scene) index d.value {})

def giftsOf (rule : Igata.Model.SystemInfo) : MetaM (Array Gift) := do
  let env ← getEnv
  let parts ← itemParts rule.goal
  let some (.defnInfo { value := body, .. }) := env.find? rule.name | return #[]
  let gift (maker : Option Name) (origins : Array Origin) : Gift := { maker, parts := settle origins }
  let tracing : Tracing (Array Gift) := do
    let (handed, made) := (← giftsIn parts body).partition (·.all (· matches .handed))
    let made := made.map (gift none)
    if handed.isEmpty then return made
    let reads := wholeReads parts rule body
    if reads.isEmpty then return made ++ handed.map (gift none)
    let mut all := made
    for (scene, read) in reads do
      let mut passed := #[]
      for (place, source) in ← makersOf parts rule.goal scene read do
        passed := passed ++ source.gifts.map (gift (some place))
        for maker in reached env source.names.toList {} #[] do
          if let some (.defnInfo d) := env.find? maker then passed := passed ++ (← giftsIn parts d.value).map (gift (some maker))
      all := all ++ if passed.isEmpty then handed.map (gift none) else passed
    return all
  return unique (← tracing.run (← IO.mkRef {}))
end Gives
