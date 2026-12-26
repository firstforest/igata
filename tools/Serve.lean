import Lean
import Igata
open Lean Elab Compiler.LCNF

-- Leanの版を上げると壊れやすい
elab "hidden% " m:ident n:ident : term => return mkConst (mkPrivateNameCore m.getId n.getId)

namespace Serve

structure Piece where
  name : Name
  source : String
  start : Environment
  snap : IncrementalState
  env : Environment
  ok : Bool
  notes : Array Json
  ms : Nat
  stamp : Nat
  startStamp : Nat
  code : String := ""

structure Source where
  name : Name
  text : String
  imports : Array Name
deriving Inhabited

def pathOf (n : Name) : System.FilePath := s!"{n.getPrefix}/{n.getString!}.lean"

def readSource (n : Name) : IO Source := do
  let text ← IO.FS.readFile (pathOf n)
  let (hdr, _, _) ← Parser.parseHeader (Parser.mkInputContext text (pathOf n).toString)
  return { name := n, text, imports := (HeaderSyntax.imports hdr).map (·.module) }

def message (path : String) (m : Message) : IO Json := do
  return Json.mkObj [("file", path), ("line", m.pos.line), ("column", m.pos.column),
    ("severity", match m.severity with | .error => "error" | .warning => "warning" | .information => "info"),
    ("text", (← m.data.toString).trimAscii.toString)]

def freshStart (env : Environment) (n : Name) : Environment :=
  let env := env.setMainModule n
  let env := impureExt.setState env {}
  let env := closedTermCacheExt.setState env {}
  (hidden% Lean.Compiler.LCNF.SimpleGroundExpr Lean.Compiler.LCNF.simpleGroundDeclExt).setState env {}

-- 空にしないと、wasmに入れていないLean本体の特殊化済み関数が選ばれる
def withoutLeanCode (env : Environment) : Environment :=
  SimplePersistentEnvExtension.setState (hidden% Lean.Compiler.LCNF.Specialize Lean.Compiler.LCNF.Specialize.specCacheExt) env {}

def emit (n : Name) (env : Environment) : IO String := do
  let ctx : Core.Context := { fileName := "<emit>", fileMap := default }
  return (← (emitC n).toIO ctx { env }).1

def placeOf (env : Environment) : Name → Position
  | .anonymous => ⟨0, 0⟩
  | n@(.str p _) | n@(.num p _) => ((declRangeExt.find? env n).map (·.range.pos)).getD (placeOf env p)

-- ファイルをつないで検査するので、よそのファイルの `private` な作り方と欄を使っても、Leanは止めない。
-- ほかの `private` はLeanが止め、補助の定義はLean自身が使い回すので、見ない
def trespasses (path : String) (module : Name) (start env : Environment) : Array Json := Id.run do
  let mut out := #[]
  for (n, c) in env.constants.map₂.toList do
    if start.constants.map₂.contains n || c.isTheorem || Meta.isMatcherCore env n then continue
    let some v := c.value? (allowOpaque := true) | continue
    for used in v.getUsedConstants do
      if !(env.isConstructor used || env.isProjectionFn used) || !isPrivateName used || !start.constants.map₂.contains used || mkPrivateNameCore module (privateToUserName used) == used then continue
      let place := placeOf env n
      let what := match env.find? used with
        | some (.ctorInfo i) => s!"{i.induct} をじかに作るか、分解しています。{i.induct} のあるファイルの関数か遷移を使います。"
        | _ => s!"よそのファイルの private な欄 {privateToUserName used} を使っています。"
      out := out.push (Json.mkObj [("file", path), ("line", place.line), ("column", place.column), ("severity", "error"), ("text", s!"{privateToUserName n} が、{what}")])
  return out

def check (src : Source) (start : Environment) (startStamp : Nat) (old : Option Piece) (stamp : Nat) : IO Piece := do
  let t0 ← IO.monoMsNow
  let path := (pathOf src.name).toString
  let ictx := Parser.mkInputContext src.text path
  let (_, ps, hm) ← Parser.parseHeader ictx
  let old := old.filter (·.startStamp == startStamp)
  let start := (old.map (·.start)).getD (freshStart start src.name)
  let opts : Options := (Elab.async.set {} true).set `linter.all false
  let snap ← IO.processCommandsIncrementally ictx ps (Command.mkState start hm opts) (old.map (·.snap))
  let msgs := snap.commandState.messages
  let notes ← msgs.toArray.mapM (message path)
  let env := snap.commandState.env
  let crossed := if msgs.hasErrors then #[] else trespasses path src.name start env
  let notes := notes ++ crossed
  let ok := !msgs.hasErrors && crossed.isEmpty
  return { name := src.name, source := src.text, start, snap, env, ok, notes, ms := (← IO.monoMsNow) - t0, stamp, startStamp, code := ← if ok then emit src.name env else pure "" }

def isGame (env : Environment) (n : Name) : Bool := (env.getModuleIdxFor? n).isNone && (env.find? n).isSome

def label (env : Environment) (n : Name) : IO (Option String) := do
  let some d ← findDocString? env n | return none
  return some ((d.trimAscii.toString.splitOn "\n")[0]!.splitOn "。")[0]!

partial def fingerprint (env : Environment) (root : Name) : UInt64 × Bool :=
  let ((h, functionFree), _) := (go root).run {}
  (h, functionFree)
where
  go (n : Name) : StateM NameSet (UInt64 × Bool) := do
    if (← get).contains n || !isGame env n then return (hash n, true)
    modify (·.insert n)
    let some c := env.find? n | return (hash n, true)
    let mut h := mixHash (hash n) (hash c.type)
    let mut functionFree := true
    let mut deps := c.type.getUsedConstants
    match c with
    | .inductInfo i =>
      if let some s := getStructureInfo? env n then h := mixHash h (hash s.fieldNames)
      for ctor in i.ctors do
        if let some ci := env.find? ctor then
          h := mixHash h (mixHash (hash ctor) (hash ci.type))
          deps := deps ++ ci.type.getUsedConstants
          if hasFunctionField env ci.type then functionFree := false
    | .defnInfo d => h := mixHash h (hash d.value); deps := deps ++ d.value.getUsedConstants
    | .opaqueInfo d => h := mixHash h (hash d.value); deps := deps ++ d.value.getUsedConstants
    | _ => pure ()
    for d in deps do
      let (k, p) ← go d
      h := mixHash h k; functionFree := functionFree && p
    return (h, functionFree)
  hasFunctionField (_env : Environment) : Expr → Bool
    | .forallE _ t b _ => (t.isForall && !endsInProp t) || hasFunctionField _env b
    | _ => false
  endsInProp : Expr → Bool
    | .forallE _ _ b _ => endsInProp b
    | .sort .. => false
    | e => !(e.getAppFn.isConst && isDataHead e.getAppFn.constName!) && !e.isFVar && !e.isBVar
  isDataHead (n : Name) : Bool := match env.find? n with
    | some c => match c.type.getForallBody with | .sort .zero => false | _ => true
    | none => true

partial def holds (env : Environment) (how : String) (e : Expr) : Array (Name × String) :=
  let e := e.consumeMData
  let args := e.getAppArgs
  match e.getAppFn with
  | .const n _ =>
    if n == ``Option then holds env (if how == "one" then "maybe" else how) args[0]!
    else if n == ``Array || n == ``List then holds env "many" args[0]!
    else if n == `Igata.Crowd then holds env "crowd" args[1]!
    else if n == `Igata.Ref then #[(`Igata.Ref, "ref")]
    else if isGame env n then
      if let some (.defnInfo d) := env.find? n then
        if d.type.isSort then holds env how d.value else #[(n, how)]
      else #[(n, how)]
    else args.flatMap (holds env how)
  | .lam _ t b _ => holds env how t ++ holds env how b
  | _ => #[]

def shortType (env : Environment) (root : Name) (e : Expr) : IO String := do
  let ctx : Core.Context := { fileName := "<model>", fileMap := default, openDecls := [.simple root [], .simple `Igata []], currNamespace := root }
  let (f, _) ← ((Meta.MetaM.run' (Meta.ppExpr e)).toIO ctx { env })
  return f.pretty.replace "\n" " "

def isPropType (env : Environment) (t : Expr) (ctx : LocalContext) (insts : LocalInstances) : IO Bool := do
  let c : Core.Context := { fileName := "<model>", fileMap := default }
  let (r, _) ← ((Meta.MetaM.run' (Meta.isProp t) { lctx := ctx, localInstances := insts }).toIO c { env })
  return r

structure Field where
  name : String
  label : Option String
  type : String
  holds : Array (Name × String)
  proof : Bool

def fieldsOf (env : Environment) (root : Name) (ctor : Name) (structure? : Option Name) : IO (Array Field) := do
  let some (.ctorInfo ci) := env.find? ctor | return #[]
  let core : Core.Context := { fileName := "<model>", fileMap := default, openDecls := [.simple root [], .simple `Igata []], currNamespace := root }
  let act : MetaM (Array Field) := Meta.forallTelescope ci.type fun xs _ => do
    xs[ci.numParams:].toArray.mapM fun x => do
      let d ← x.fvarId!.getDecl
      let ty := d.type
      let lbl ← match structure? with
        | some s => (label env (s ++ d.userName) : IO _)
        | none => pure none
      return { name := d.userName.eraseMacroScopes.toString, label := lbl, type := (← Meta.ppExpr ty).pretty.replace "\n" " ",
               holds := holds env "one" ty, proof := ← Meta.isProp ty }
  let (r, _) ← (Meta.MetaM.run' act).toIO core { env }
  return r

def fieldJson (f : Field) : Json := Json.mkObj [("name", f.name), ("label", toJson f.label), ("type", f.type), ("proof", f.proof),
  ("holds", toJson (f.holds.map fun (n, h) => Json.arr #[toJson n.toString, toJson h]))]

partial def typesFrom (env : Environment) (root : Name) (todo : List Name) (seen : NameSet) (out : Array Json) : IO (Array Json) := do
  match todo with
  | [] => return out
  | n :: todo =>
    if seen.contains n || !isGame env n then typesFrom env root todo seen out else
    let some (.inductInfo i) := env.find? n | typesFrom env root todo (seen.insert n) out
    let isStruct := isStructure env n
    let mut variants : Array Json := #[]
    let mut next : List Name := []
    for c in i.ctors do
      let fs ← fieldsOf env root c (if isStruct then some n else none)
      next := next ++ (fs.flatMap (·.holds.map (·.1))).toList
      variants := variants.push (Json.mkObj [("name", toJson c.eraseMacroScopes.componentsRev.head!.toString), ("label", toJson (← label env c)), ("fields", toJson (fs.map fieldJson))])
    let j := Json.mkObj [("name", n.toString), ("label", toJson (← label env n)), ("kind", if isStruct then "structure" else "choice"), ("variants", toJson variants),
      ("traits", toJson (((Igata.Model.holders env).find? (·.1 == n)).map (·.2.map (·.toString)) |>.getD #[]))]
    typesFrom env root (todo ++ next) (seen.insert n) (out.push j)

def loopholes (env : Environment) (ms : Array Igata.Model.Machine) : Array (Name × Name) := Id.run do
  let mut out := #[]
  let ctors := ms.flatMap fun m => m.states.filterMap fun s => match env.find? s with
    | some (.inductInfo i) => i.ctors.head?.map (s, ·)
    | _ => none
  let listed := ms.flatMap fun m => m.transitions.map (·.name)
  for (n, c) in env.constants.map₂.toList do
    let some v := c.value? | continue
    if n.isInternalDetail || listed.any (·.isPrefixOf n) then continue
    let used := v.getUsedConstants
    for (s, ctor) in ctors do
      if used.contains ctor && !s.isPrefixOf n && !(Meta.isInstanceCore env n) then out := out.push (n, s)
  return out

def modelJson (env : Environment) : IO Json := do
  let ms := (Igata.Model.machines env)
  let machines ← ms.mapM fun m => do
    let states ← m.states.mapM fun s => return Json.mkObj [("name", s.toString), ("label", toJson (← label env s))]
    let trans ← m.transitions.mapM fun t => do return Json.mkObj [("name", t.name.toString), ("label", toJson (← label env t.name)),
      ("from", toJson (t.source.map (·.toString))), ("to", toJson (t.targets.map fun x => x.map (·.toString)))]
    return Json.mkObj [("name", m.name.toString), ("label", toJson (← label env m.name)), ("states", toJson states), ("transitions", toJson trans)]
  let types ← typesFrom env `Game [`Game.World] {} #[]
  let traits ← (Igata.Model.traits env).mapM fun t => do
    let actions ← t.actions.mapM fun a => return Json.mkObj [("name", a.name.toString), ("label", toJson (← label env (t.name ++ a.name)))]
    let fields ← fieldsOf env `Game (t.name ++ `Self ++ `mk) (some (t.name ++ `Self))
    return Json.mkObj [("name", t.name.toString), ("label", toJson (← label env t.name)), ("fields", toJson (fields.map fieldJson)), ("actions", toJson actions)]
  let knobs := (Igata.Model.knobs env).map fun k => Json.mkObj [("name", k.name), ("label", k.label), ("lo", toJson k.lo), ("hi", toJson k.hi), ("default", toJson k.default), ("color", toJson k.color)]
  return Json.mkObj [("machines", toJson machines), ("types", toJson types), ("traits", toJson traits), ("knobs", toJson knobs),
    ("loopholes", toJson ((loopholes env ms).map fun (n, s) => Json.arr #[toJson n.toString, toJson s.toString]))]

def contract : List (Name × String) := [
  (`Game.init, "UInt32 → Game.World"),
  (`Game.step, "Game.Tuning → Game.World → Igata.Input → Game.World × Array Game.Cue"),
  (`Game.look, "Game.Tuning → Game.World → FloatArray"),
  (`Game.heard, "Array Game.Cue → FloatArray"),
  (`Game.dump, "Game.World → String")]

-- node igata.mjs test の時だけ要る
def testContract : List (Name × String) := [
  (`Test.scenario, "Game.Tuning → UInt32 → String"),
  (`Test.broken, "Game.Tuning → Game.World → Game.World → Array Game.Cue → String")]

def checkContract (contract : List (Name × String)) (us : Array Piece) : IO (Array Json) := do
  let mut out := #[]
  for (n, ty) in contract do
    let found := us.find? fun u => (u.env.find? n).isSome
    let bad (text : String) := Json.mkObj [("file", ""), ("line", (0 : Nat)), ("column", (0 : Nat)), ("severity", "error"), ("text", text)]
    match found with
    | none => out := out.push (bad s!"`{n} : {ty}` が見つからない")
    | some u =>
      let ctx : Core.Context := { fileName := "<contract>", fileMap := default }
      let act : MetaM Bool := do
        let .ok stx := Parser.runParserCategory (← getEnv) `term ty | return false
        let want ← Term.TermElabM.run' (Term.elabType stx)
        Meta.isDefEq want (← getConstInfo n).type
      let (ok, _) ← (Meta.MetaM.run' act).toIO ctx { env := u.env }
      unless ok do out := out.push (bad s!"`{n}` の型は `{ty}` でないといけない")
  return out

def localConstants (env : Environment) : PersistentHashMap Name ConstantInfo := env.constants.map₂

def kind : ConstantInfo → Nat
  | .axiomInfo _ => 0 | .defnInfo _ => 1 | .thmInfo _ => 2 | .opaqueInfo _ => 3
  | .quotInfo _ => 4 | .inductInfo _ => 5 | .ctorInfo _ => 6 | .recInfo _ => 7

def knobText (env : Environment) : String := (toJson ((Igata.Model.knobs env).map fun k => (k.name, k.label, toJson k.lo, toJson k.hi, toJson k.default))).compress

-- 使い回しの条件は docs/reload.md
structure Diff where
  old : Environment
  new : Environment
  bodyChanged : NameSet := {}
  typeChanged : NameSet := {}
  shiftedWords : Std.HashSet String := {}
  patch : Array ConstantInfo := #[]

def sameType (a b : PersistentHashMap Name ConstantInfo) (x y : ConstantInfo) : Bool :=
  kind x == kind y && x.levelParams == y.levelParams && x.type == y.type && match x, y with
    | .inductInfo i, .inductInfo j => i.ctors == j.ctors && i.ctors.all fun c => match a.find? c, b.find? c with
      | some p, some q => p.type == q.type
      | _, _ => false
    | _, _ => true

def diff? (old new : Environment) : Option Diff := do
  if knobText old != knobText new then failure
  let a := localConstants old; let b := localConstants new
  let mut d : Diff := { old, new }
  let gone (n : Name) := a.contains n && !b.contains n
  let fresh (n : Name) := b.contains n && !a.contains n
  -- burn.Next のような名前は、外側の burn を書かないと使えない
  let word (inside : Name → Bool) (n : Name) (w : Std.HashSet String) : Std.HashSet String :=
    if n.isInternalDetail || inside n.getPrefix then w else match n with
      | .str _ s => w.insert s
      | _ => w
  for (n, x) in a do
    match b.find? n with
    | none =>
      if extendsLean x || (Meta.isInstanceCore old n && !gone n.getPrefix) then failure
      d := { d with typeChanged := d.typeChanged.insert n, shiftedWords := word gone n d.shiftedWords }
    | some y =>
      if !sameType a b x y then
        if extendsLean y || Meta.isInstanceCore new n then failure
        d := { d with typeChanged := d.typeChanged.insert n, patch := d.patch.push y }
      else if x.value? (allowOpaque := true) != y.value? (allowOpaque := true) then
        if extendsLean y then failure
        d := if x.type.getForallBody.isSort then { d with typeChanged := d.typeChanged.insert n, patch := d.patch.push y }
          else { d with bodyChanged := d.bodyChanged.insert n, patch := d.patch.push y }
  for (n, y) in b do
    unless a.contains n do
      -- 新しい型に付いてくるインスタンスは、その型を書かないと使われない
      if extendsLean y || (Meta.isInstanceCore new n && !fresh n.getPrefix) then failure
      d := { d with patch := d.patch.push y, shiftedWords := word fresh n d.shiftedWords }
  return d
where
  extendsLean (c : ConstantInfo) : Bool := c.type.getUsedConstants.any (`Lean).isPrefixOf

def wordsOf (source : String) : Array String :=
  (source.split fun c => !(isIdRest c)).toArray.map (·.toString)

def uses (c : ConstantInfo) : Array Name :=
  match c.value? (allowOpaque := true) with
  | some v => c.type.getUsedConstants ++ v.getUsedConstants
  | none => match c with
    | .inductInfo i => c.type.getUsedConstants ++ i.ctors.toArray
    | _ => c.type.getUsedConstants

partial def reaches (env : Environment) (changed : NameSet) (n : Name) : StateM (NameMap Bool) Bool := do
  if changed.contains n then return true
  if let some b := (← get).find? n then return b
  modify (·.insert n false)
  let some c := (localConstants env).find? n | return false
  for d in uses c do
    if ← reaches env changed d then
      modify (·.insert n true); return true
  return false

def unfolds (env : Environment) (n : Name) : CoreM Bool := do
  if Meta.isMatcherCore env n then return true
  for m in [n, n ++ `_redArg] do
    for ext in [baseExt, monoExt] do
      if let some d := getDeclCore? env ext m then
        if ← withEnv env d.isTemplateLike then return true
        if let .code c := d.value then
          if !d.noinlineAttr && c.sizeLe ({} : ConfigOptions).smallThreshold then return true
  return false

def sameSignature (d : Diff) (n : Name) : Bool :=
  match getSigCore? d.old impureSigExt n, getSigCore? d.new impureSigExt n with
  | some a, some b => a.type == b.type && a.params.map (fun p => (p.type, p.borrow)) == b.params.map (fun p => (p.type, p.borrow))
      && UnreachableBranches.getFunctionSummary? d.old n == UnreachableBranches.getFunctionSummary? d.new n
  | none, none => true
  | _, _ => false

def isNamedFunction (env : Environment) (n : Name) : Bool :=
  let n := match n with | .str p "_redArg" => p | .str p "_boxed" => p | n => n
  env.contains n

def codeDepends (d : Diff) (mine : Array ConstantInfo) (env : Environment) : CoreM (Option String) := do
  let mut todo := (mine.flatMap uses).toList
  let mut seen : NameSet := {}
  repeat
    match todo with
    | [] => break
    | n :: rest =>
      todo := rest
      if seen.contains n then continue
      seen := seen.insert n
      let some c := (localConstants d.old).find? n | continue
      unless c.hasValue (allowOpaque := true) do continue
      if (← Meta.MetaM.run' (Meta.isProp c.type)) then continue
      let changed := d.bodyChanged.contains n
      if (← unfolds d.old n) || (← unfolds d.new n) then
        if changed then return some s!"{n} が展開される"
        todo := (uses c).toList ++ todo
      else if changed && !c.type.isForall then return some s!"{n} は定数"
  let (_, sigs) ← withEnv env do collectUsedDecls (← getLocalImpureDecls)
  for s in sigs do
    if (getSigCore? d.old impureSigExt s.name).isSome && (d.old.getModuleIdxFor? s.name).isNone && isGameName s.name then
      unless isNamedFunction d.old s.name do return some s!"部品 {s.name} を使う"
      unless sameSignature d s.name do return some s!"{s.name} の呼び出し方が違う"
  return none
where isGameName (n : Name) : Bool := !(`Igata).isPrefixOf n

def staleReason (d : Diff) (p : Piece) : IO (Option String) := do
  if let some w := (wordsOf p.source).find? d.shiftedWords.contains then return some s!"「{w}」の指す物が変わりうる"
  let before := localConstants p.start
  let mine := (localConstants p.env).foldl (init := #[]) fun out n c => if before.contains n then out else out.push c
  let mut memo : NameMap Bool := {}
  let mut typeMemo : NameMap Bool := {}
  let kernel := d.patch.foldl (hidden% Lean.Environment Lean.Kernel.Environment.add) p.env.toKernelEnv
  let patched := Environment.ofKernelEnv kernel
  for c in mine do
    let (hit, memo') := (reaches p.env d.typeChanged c.name).run typeMemo
    typeMemo := memo'
    if hit then return some s!"{c.name} が、型の変わった物を使う"
    let (hit, memo') := (reaches p.env d.bodyChanged c.name).run memo
    memo := memo'
    unless hit do continue
    match c with
    | .defnInfo _ | .thmInfo _ | .opaqueInfo _ =>
      let some v := c.value? (allowOpaque := true) | return some s!"{c.name}"
      match Kernel.check patched {} v with
      | .ok t => match Kernel.isDefEq patched {} t c.type with
        | .ok true => pure ()
        | _ => return some s!"{c.name} の型が合わなくなる"
      | .error _ => return some s!"{c.name} の型が合わなくなる"
    | _ => return some s!"{c.name} の型が、変わった関数を使う"
  let ctx : Core.Context := { fileName := "<reuse>", fileMap := default }
  let (r, _) ← (codeDepends d mine p.env).toIO ctx { env := p.env }
  return r

structure State where
  base : Environment
  /-- `Game` のほかに検査するフォルダ -/
  extra : List String := []
  trunk : Array Piece := #[]
  leaves : Array Piece := #[]
  stamp : Nat := 0
  written : NameMap String := {}
  model : Json := .null
  modelStamp : Nat := 0
  fingerprint : UInt64 × Bool := (0, false)

partial def dependents (all : Array Source) (ns : Array Name) : Array Name :=
  let more := all.filterMap fun s => if !ns.contains s.name && s.imports.any ns.contains then some s.name else none
  if more.isEmpty then ns else dependents all (ns ++ more)

partial def order (all : Array Source) (todo : List Name) (done : Array Source) : Except String (Array Source) := do
  match todo with
  | [] => return done
  | _ =>
    let ready := todo.filter fun n => (all.find? (·.name == n)).any fun s => s.imports.all fun i => !(todo.contains i)
    if ready.isEmpty then throw s!"importが輪になっている: {todo}"
    -- よく使われる規則を直した時に、関係のないファイルを間に挟まない
    let users (n : Name) := (dependents all #[n]).size
    let ready := (ready.map fun n => (users n, n)).toArray.qsort (fun a b => a.1 < b.1 || (a.1 == b.1 && Name.lt a.2 b.2)) |>.map (·.2)
    order all (todo.filter (!ready.contains ·)) (done ++ ready.filterMap fun n => all.find? (·.name == n))

def failure (notes : Array Json) : Json := Json.mkObj [("ok", false), ("notes", toJson notes)]
def stopped : Json := Json.mkObj [("stopped", true)]
def note (file text : String) : Json := Json.mkObj [("file", file), ("line", (0 : Nat)), ("column", (0 : Nat)), ("severity", "error"), ("text", text)]

partial def await (stop : IO Bool) (t : Task (Except IO.Error α)) : IO (Option α) := do
  if ← IO.hasFinished t then return some (← IO.ofExcept t.get)
  if ← stop then return none
  IO.sleep 1
  await stop t

def build (st : State) (out : System.FilePath) (whole : Bool) (stop : IO Bool) : IO (State × Json) := do
  let before := st -- 途中までの結果を残すと、次の使い回しができなくなる
  let names ← ("Game" :: st.extra).toArray.flatMapM fun (dir : String) => do
    return (← System.FilePath.readDir ⟨dir⟩).filterMap fun f => if f.fileName.endsWith ".lean" then some (.str (.mkSimple dir) (f.fileName.dropEnd 5).toString) else none
  let all ← (names.qsort Name.lt).mapM readSource
  let isTrunk (s : Source) := all.any (·.imports.contains s.name)
  let trunkSrc ← match order all (all.filter isTrunk |>.map (·.name)).toList #[] with
    | .error e => return (st, failure #[note "Game" e])
    | .ok o => pure o
  let leafSrc := all.filter (!isTrunk ·)
  let mut st := st
  if st.trunk.map (·.name) != trunkSrc.map (·.name) then st := { st with trunk := #[], leaves := #[] }
  let mut times : Array (String × Nat) := #[]
  let mut why : Array String := #[]
  let mut diff : Option (Nat × Nat × Option Diff) := none
  let mut checkedUpTo := 0
  let endOf (st : State) (k : Nat) : Environment × Nat := if k = 0 then (st.base, 0) else match st.trunk[k - 1]? with
    | some p => (p.env, p.stamp)
    | none => (st.base, 0)
  for i in [0:trunkSrc.size] do
    let s := trunkSrc[i]!
    let mut need := true
    if let some p := st.trunk[i]? then
      if p.source == s.text then
        let (env, stamp) := endOf st i
        if checkedUpTo == i && p.startStamp == stamp then need := false; checkedUpTo := i + 1
        else if !whole then
          -- 使い回しが続く間は、最初に使い回したファイルの出発点との差だけで足りる
          let (first, now, nowStamp) := if checkedUpTo == i then (p, env, stamp) else ((st.trunk[checkedUpTo]?).getD p, (endOf st checkedUpTo).1, (endOf st checkedUpTo).2)
          if checkedUpTo == i || p.startStamp == (endOf st i).2 then
            unless diff.any fun (a, b, _) => a == first.startStamp && b == nowStamp do diff := some (first.startStamp, nowStamp, diff? first.start now)
            if let some (_, _, some d) := diff then
              match ← staleReason d p with
              | none => need := false
              | some r => why := why.push s!"{s.name}: {r}"
            else why := why.push s!"{s.name}: 上のファイルの構文かつまみが変わった"
    if need then
      for j in [checkedUpTo:i + 1] do
        let (env, startStamp) := endOf st j
        st := { st with stamp := st.stamp + 1 }
        let some u ← await stop (← IO.asTask (check trunkSrc[j]! env startStamp st.trunk[j]? st.stamp)) | return (before, stopped)
        times := times.push (u.name.toString, u.ms)
        if !u.ok then return (st, failure u.notes)
        st := { st with trunk := if j < st.trunk.size then st.trunk.set! j u else st.trunk.push u }
        checkedUpTo := j + 1
  let mut again : Array Source := #[]
  for s in leafSrc do
    let mut need := true
    if let some p := st.leaves.find? (·.name == s.name) then
      if p.source == s.text then
        let (_, last) := endOf st trunkSrc.size
        if checkedUpTo == trunkSrc.size && p.startStamp == last then need := false
        else if !whole && (checkedUpTo == trunkSrc.size || p.startStamp == last) then
          let first := if checkedUpTo == trunkSrc.size then p else (st.trunk[checkedUpTo]?).getD p
          let (now, nowStamp) := endOf st checkedUpTo
          unless diff.any fun (a, b, _) => a == first.startStamp && b == nowStamp do diff := some (first.startStamp, nowStamp, diff? first.start now)
          if let some (_, _, some d) := diff then
            match ← staleReason d p with
            | none => need := false
            | some r => why := why.push s!"{s.name}: {r}"
          else why := why.push s!"{s.name}: 上のファイルの構文かつまみが変わった"
    if need then again := again.push s
  if !again.isEmpty then
    for j in [checkedUpTo:trunkSrc.size] do
      let (env, startStamp) := endOf st j
      st := { st with stamp := st.stamp + 1 }
      let some u ← await stop (← IO.asTask (check trunkSrc[j]! env startStamp st.trunk[j]? st.stamp)) | return (before, stopped)
      times := times.push (u.name.toString, u.ms)
      if !u.ok then return (st, failure u.notes)
      st := { st with trunk := st.trunk.set! j u }
      checkedUpTo := j + 1
    let (env, startStamp) := endOf st trunkSrc.size
    let mut tasks := #[]
    for s in again do
      st := { st with stamp := st.stamp + 1 }
      let k := st.stamp; let old := st.leaves.find? (·.name == s.name)
      tasks := tasks.push (← IO.asTask (check s env startStamp old k))
    let mut bad := #[]
    for t in tasks do
      let some u ← await stop t | return (before, stopped)
      times := times.push (u.name.toString, u.ms)
      if u.ok then st := { st with leaves := (st.leaves.filter (·.name != u.name)).push u } else bad := bad ++ u.notes
    if !bad.isEmpty then return (st, failure bad)
  st := { st with leaves := leafSrc.filterMap fun s => st.leaves.find? (·.name == s.name) }
  let us := st.trunk ++ st.leaves
  let extra ← checkContract (contract ++ if st.extra.contains "Test" then testContract else []) us
  if !extra.isEmpty then return (st, failure extra)
  let t0 ← IO.monoMsNow
  let (env, last) := endOf st trunkSrc.size
  let hidden := [`Game.World, `Game.Tuning].filter fun n => (env.find? n).isNone
  if !hidden.isEmpty then return (st, failure #[note "Game" s!"{hidden} は、ほかのファイルから読み込まれるファイルに置く"])
  -- 使い回し中は型の構成が前と同じ。説明文は settle で読み直す
  if checkedUpTo == trunkSrc.size && (st.model.isNull || st.modelStamp != last) then
    st := { st with model := ← modelJson env, modelStamp := last, fingerprint := fingerprint env `Game.World }
  let mut changed := #[]
  for u in us do
    if st.written.find? u.name != some u.code then
      IO.FS.writeFile (out / s!"{u.name}.c") u.code
      changed := changed.push u.name.toString
      st := { st with written := st.written.insert u.name u.code }
  times := times.push ("rest", (← IO.monoMsNow) - t0)
  let settled := checkedUpTo == trunkSrc.size && st.leaves.all (·.startStamp == last)
  return (st, Json.mkObj [("ok", true), ("notes", toJson (us.flatMap (·.notes))), ("changed", toJson changed),
    ("hears", toJson ((us.find? fun u => u.env.contains `Game.heard && !u.start.contains `Game.heard).map (·.name.toString))),
    ("order", toJson (us.map (·.name.toString))), ("fingerprint", if st.fingerprint.2 then toJson (toString st.fingerprint.1) else Json.null),
    ("model", st.model), ("settled", settled), ("why", toJson why), ("ms", Json.mkObj (times.map fun (n, t) => (n, toJson t)).toList)])
end Serve

unsafe def main (extra : List String) : IO Unit := do
  let some home := (← IO.appPath).parent >>= (·.parent) | throw (.userError "Leanの場所が分からない")
  initSearchPath home
  enableInitializersExecution
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  let base ← importModules (loadExts := true) #[{ module := `Init }, { module := `Igata }] {} (trustLevel := 0)
  let mut st : Serve.State := { base := Serve.withoutLeanCode base, extra }
  stdout.putStrLn "{\"ready\":true}"; stdout.flush
  -- settle の途中でも次の命令に気づけるよう、別の糸で読む
  let waiting ← IO.mkRef (#[] : Array String)
  let closed ← IO.mkRef false
  let _ ← IO.asTask (prio := .dedicated) do
    repeat
      let line := (← stdin.getLine).trimAscii.toString
      if line.isEmpty then closed.set true; break
      waiting.modify (·.push line)
  repeat
    let lines ← waiting.modifyGet fun w => (w.extract 0 1, w.extract 1 w.size)
    let some line := lines[0]? | do
      if ← closed.get then break
      IO.sleep 1; continue
    let words := (line.splitOn " ").toArray
    let whole := words[0]! == "settle"
    let stop : IO Bool := if whole then return !(← waiting.get).isEmpty else return false
    let reply ← try
        let (s, j) ← Serve.build st (line.drop (words[0]!.length + 1)).toString whole stop
        st := s; pure j
      catch e => pure (Serve.failure #[Serve.note "" (toString e)])
    stdout.putStrLn reply.compress; stdout.flush
