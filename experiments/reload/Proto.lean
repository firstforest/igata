import Lean
import Igata
open Lean Elab Compiler.LCNF

elab "hidden% " m:ident n:ident : term => return mkConst (mkPrivateNameCore m.getId n.getId)

namespace P
abbrev Ext := PersistentEnvExtension EnvExtensionEntry EnvExtensionEntry EnvExtensionState
instance : Inhabited EnvExtensionState := ⟨unsafe unsafeCast ()⟩

inductive How | replay | entries | scoped | structures
structure Plan where
  raw : Array (EnvExtension EnvExtensionState)
  carry : Array (Ext × How)

def listed : List Name := [`Lean.aliasExtension, `Lean.classExtension, `Lean.Meta.Match.Extension.extension, `Lean.Meta.defaultInstanceExtension,
  `Igata.Model.traitExt, `Igata.Model.holderExt, `Igata.Model.machineExt, `Igata.Model.knobExt, `Igata.Model.tuningExt]

def overwriting : List Name := [`Lean.IR.declMapExt, `Lean.Compiler.LCNF.UnreachableBranches.functionSummariesExt, `Lean.Compiler.LCNF.specExtension]

def mkPlan : IO Plan := do
  let raw := (← (hidden% Lean.Environment Lean.EnvExtension.envExtensionsRef).get).filter fun e => e.replay?.isSome && !overwriting.contains (privateToUserName e.name)
  let sc ← scopedEnvExtensionsRef.get
  let carry := (← persistentEnvExtensionsRef.get).filterMap fun p =>
    if overwriting.contains (privateToUserName p.name) then some (p, .entries)
    else if p.toEnvExtension.replay?.isSome then none
    else if sc.any (·.ext.name == p.name) then some (p, .scoped)
    else if listed.contains p.name || privateToUserName p.name == `Lean.namespacesExt then some (p, .entries)
    else if privateToUserName p.name == `Lean.structureExt then some (p, .structures)
    else none
  return { raw, carry }

unsafe def same (a b : EnvExtensionState) : Bool := ptrAddrUnsafe a == ptrAddrUnsafe b

def newOf (new old : List α) : List α := (new.take (new.length - old.length)).reverse

structure Delta where
  exts : Array (Environment → Environment)
  added : Array ConstantInfo
  names : List Name
  source : Environment

unsafe def deltaOf (plan : Plan) (old new : Environment) (added : Array ConstantInfo) : Delta := Id.run do
  let names := added.toList.map (·.name)
  let mut exts : Array (Environment → Environment) := #[]
  for e in plan.raw do
    let a := e.getState (asyncMode := .local) old; let b := e.getState (asyncMode := .local) new
    if same a b then continue
    if let some f := e.replay? then exts := exts.push fun dest => e.modifyState (asyncMode := .local) (log := .unlogged) dest (f a b names)
  for (p, how) in plan.carry do
    let a := p.getState (asyncMode := .local) old; let b := p.getState (asyncMode := .local) new
    if same a b then continue
    let es : List EnvExtensionEntry := match how with
      | .entries => newOf (unsafeCast b : List EnvExtensionEntry × Unit).1 (unsafeCast a : List EnvExtensionEntry × Unit).1
      | .scoped => unsafeCast (newOf (unsafeCast b : ScopedEnvExtension.StateStack NonScalar NonScalar NonScalar).newEntries (unsafeCast a : ScopedEnvExtension.StateStack NonScalar NonScalar NonScalar).newEntries)
      | .structures => names.filterMap fun n => (getStructureInfo? new n).map unsafeCast
      | .replay => []
    unless es.isEmpty do exts := exts.push fun dest => es.foldl (fun dest e => p.modifyState (asyncMode := .local) (log := .unlogged) dest (p.addEntryFn · e)) dest
  return { exts, added, names, source := new }

def kernelOf (env : Environment) : Kernel.Environment :=
  let c := env.checked.get
  let b := (hidden% Lean.Environment Lean.VisibilityMap.private) ((hidden% Lean.Environment Lean.Environment.base) env)
  (hidden% Lean.Environment Lean.Kernel.Environment.mk) c.constants c.quotInit c.diagnostics c.importedExtraConsts
    ((hidden% Lean.Environment Lean.Kernel.Environment.extensions) b) ((hidden% Lean.Environment Lean.Kernel.Environment.irBaseExts) b) ((hidden% Lean.Environment Lean.Kernel.Environment.extGens) b) b.trackedGen b.header

/-- `env` に、定数と拡張の状態を差し替えて載せる。型クラス探索の控えは捨てる -/
def dressed (env : Environment) (k : Kernel.Environment) (sources : List (Environment × List Name)) : Environment :=
  let ctxs := sources.foldl (fun m (e, ns) =>
    let from_ := (hidden% Lean.Environment Lean.Environment.localRealizationCtxMap) e
    ns.foldl (fun m n => match from_.find? n with | some c => m.insert n c | none => m) m) ((hidden% Lean.Environment Lean.Environment.localRealizationCtxMap) env)
  (hidden% Lean.Environment Lean.Environment.mk) ((hidden% Lean.Environment Lean.VisibilityMap.mk) k k) ((hidden% Lean.Environment Lean.Environment.serverBaseExts) env) (.pure k) default none
    ((hidden% Lean.Environment Lean.Environment.importRealizationCtx?) env) ctxs (.pure {}) false false none {} 0 {} 0

structure Node where
  file : Name
  start : Nat := 0
  text : String
  stx : Syntax
  before : Command.State
  after : Command.State
  added : Array ConstantInfo := #[]
  uses : Array Name := #[]
  decls : Array Name := #[]
  calls : Array (Name × Bool × Array Name) := #[]
  c : String := ""
  id : Nat := 0
  sealed? : Option Bool := none
  epoch : Nat := 0

unsafe def noNodeImpl : Except String Node := .error ""
instance : Nonempty Node := ⟨{ file := .anonymous, text := "", stx := .missing, before := Command.mkState (Classical.choice inferInstance), after := Command.mkState (Classical.choice inferInstance) }⟩
unsafe def noNode0 : Node := unsafeCast ()
@[implemented_by noNode0] opaque noNode : Node
instance : Inhabited Node := ⟨noNode⟩

def fresh (env : Environment) (main : Name) : Environment :=
  let env := env.setMainModule main
  let env := impureExt.setState env {}
  let env := closedTermCacheExt.setState env {}
  let env := auxDeclCacheExt.setState env default
  let env := SimplePersistentEnvExtension.setState (hidden% Lean.Compiler.LCNF.Specialize Lean.Compiler.LCNF.Specialize.specCacheExt) env {}
  (hidden% Lean.Compiler.LCNF.SimpleGroundExpr Lean.Compiler.LCNF.simpleGroundDeclExt).setState env {}

def usesOf (c : ConstantInfo) : Array Name :=
  match c.value? (allowOpaque := true) with
  | some v => c.type.getUsedConstants ++ v.getUsedConstants
  | none => match c with
    | .inductInfo i => c.type.getUsedConstants ++ i.ctors.toArray
    | _ => c.type.getUsedConstants

def locals (env : Environment) : PersistentHashMap Name ConstantInfo := (kernelOf env).constants.map₂

partial def callsOf (d : Decl .impure) : Array Name := Id.run do
  let .code c := d.value | return #[]
  return (go c #[])
where go (c : Code .impure) (acc : Array Name) : Array Name := match c with
  | .let d k => go k (match d.value with | .const n .. | .fap n .. | .pap n .. => acc.push n | _ => acc)
  | .jp d k => go k (go d.value acc)
  | .cases cs => cs.alts.foldl (fun acc a => match a with | .ctorAlt _ k _ => go k acc | .default k => go k acc) acc
  | .sset _ _ _ _ _ k _ | .uset _ _ _ k _ | .oset _ _ _ k _ | .setTag _ _ k _ | .inc _ _ _ _ k _ | .dec _ _ _ _ _ k _ | .del _ k _ => go k acc
  | _ => acc

def Clock := IO.Ref (Array (String × Nat))
@[noinline] def timed (clock : IO.Ref (Array (String × Nat))) (what : String) (act : IO α) : IO α := do
  let t ← IO.monoNanosNow; let a ← act; let d := (← IO.monoNanosNow) - t
  clock.modify fun xs => match xs.findIdx? (·.1 == what) with | some i => xs.modify i fun (w, n) => (w, n + d) | none => xs.push (what, d)
  return a

def emitNode (id : Nat) (env : Environment) (decls : Array Name) : IO String := do
  if decls.isEmpty then return ""
  return (← (emitCForDecls (.str `P s!"n{id}") decls).toIO { fileName := "", fileMap := default } { env }).1

def elabNode (clock : IO.Ref (Array (String × Nat))) (file : Name) (ictx : Parser.InputContext) (stx : Syntax) (pos : Nat) (text : String) (before : Command.State) (id : Nat) : IO (Except String Node) := do
  let before := { before with env := fresh before.env file, messages := {} }
  let ctx : Command.Context := { fileName := file.toString, fileMap := ictx.fileMap, cmdPos := ⟨pos⟩, snap? := none, cancelTk? := none }
  let st ← timed clock "elab" do
    match ← ((Lean.Elab.withLogging (Command.elabCommandTopLevel stx)).run ctx |>.run before).toIO' with
    | .ok (_, s) => pure s
    | .error _ => throw (.userError "elab")
  if st.messages.hasErrors then
    let ms ← st.messages.toList.filterMapM fun m => do if m.severity == .error then return some (← m.toString) else return none
    return .error (String.intercalate "\n" ms)
  let k := kernelOf st.env
  let old := locals before.env
  let added := (PersistentHashMap.foldlNewEntries (fun (out : Array ConstantInfo) _ c => out.push c) (k.constants.map₂) old #[])
  let ds := impureExt.getState st.env
  let mut decls := #[]; let mut calls := #[]
  for (n, d) in ds do decls := decls.push n; calls := calls.push (n, d.params.isEmpty, callsOf d)
  let c ← timed clock "emit" (emitNode id st.env decls)
  return .ok { file, start := pos, text, stx, before, after := st, added, uses := (added.flatMap usesOf).foldl (fun (s : NameSet) n => s.insert n) {} |>.toArray, decls, calls, c, id }

def parseOne (ictx : Parser.InputContext) (st : Command.State) (pos : Nat) : Syntax × Nat × MessageLog :=
  let sc := st.scopes.head!
  let (stx, ps, msgs) := Parser.parseCommand ictx { env := st.env, options := sc.opts, currNamespace := sc.currNamespace, openDecls := sc.openDecls } { pos := ⟨pos⟩, recovering := false } {}
  (stx, ps.pos.byteIdx, msgs)

structure State where
  base : Environment
  plan : Plan
  order : Array Name := #[]
  worlds : NameSet := {}
  texts : NameMap String := {}
  nodes : Array Node := #[]
  next : Nat := 0
  epoch : Nat := 0
  hiddenAll : Kernel.Environment
  seenAt : Std.HashMap Name IO.FS.SystemTime := {}
  byFile : Std.HashMap Name (Array Nat) := {}
  users : Std.HashMap Name (Array Nat) := {}
  words : Std.HashMap String (Array Nat) := {}
  callers : Std.HashMap Name (Array (Nat × Name × Bool)) := {}
  /-- 直した所の、前と後 -/
  patches : Array (Nat × Nat × Delta) := #[]

def pathOf (n : Name) : System.FilePath := s!"{n.getPrefix}/{n.getString!}.lean"

def sources : IO (Array (Name × String × Array Name)) := do
  let fs ← System.FilePath.readDir "Game"
  let ns := fs.filterMap fun f => if f.fileName.endsWith ".lean" then some (Name.str `Game (f.fileName.dropEnd 5).toString) else none
  (ns.qsort Name.lt).mapM fun n => do
    let t ← IO.FS.readFile (pathOf n)
    let (h, _, _) ← Parser.parseHeader (Parser.mkInputContext t "")
    return (n, t, (HeaderSyntax.imports h).map (·.module))

partial def sorted (all : Array (Name × String × Array Name)) (done : Array (Name × String × Array Name)) : Array (Name × String × Array Name) :=
  let ready := all.filter fun (n, _, is) => !done.any (·.1 == n) && is.all fun i => !all.any (·.1 == i) || done.any (·.1 == i)
  if ready.isEmpty then done else sorted all (done ++ ready)

def opts : Options := (Elab.async.set {} false).set `linter.all false

partial def load (st : State) : IO State := do
  let mut st := st; let mut env := st.base
  let clock ← IO.mkRef #[]
  for (n, t, _) in sorted (← sources) #[] do
    let ictx := Parser.mkInputContext t n.toString
    let (_, ps, _) ← Parser.parseHeader ictx
    let mut pos := ps.pos.byteIdx
    let mut cs := { Command.mkState (env.setMainModule n) {} opts with infoState.enabled := false }
    repeat
      let (stx, stop, msgs) := parseOne ictx cs pos
      if msgs.hasErrors then throw (.userError s!"{n}: {← msgs.toList.mapM (·.toString)}")
      if Parser.isTerminalCommand stx then break
      match ← elabNode clock n ictx stx pos (String.Pos.Raw.extract t ⟨pos⟩ ⟨stop⟩) cs st.next with
      | .error e => throw (.userError s!"{n}: {e}")
      | .ok node =>
        st := { st with nodes := st.nodes.push node, next := st.next + 1 }
        cs := node.after; pos := stop
    env := cs.env
    st := { st with order := st.order.push n, texts := st.texts.insert n t }
  return st

unsafe def rebase (st : State) (at_ : Nat) (epoch : Nat) (env : Environment) : Environment := Id.run do
  let mut env := env
  let mut any := false
  let mut sources : List (Environment × List Name) := []
  let mut fresh : Array ConstantInfo := #[]
  for (p, e, d) in st.patches do
    if p ≥ at_ || e ≤ epoch then continue
    any := true
    env := d.exts.foldl (fun env f => f env) env
    sources := (d.source, d.names) :: sources
    fresh := fresh ++ d.added
  if !any then return env
  return dressed env (fresh.foldl (hidden% Lean.Environment Lean.Kernel.Environment.add) (kernelOf env)) sources.reverse

def unfolds (env : Environment) (n : Name) : CoreM Bool := do
  if Meta.isMatcherCore env n then return true
  for m in [n, n ++ `_redArg] do
    for ext in [baseExt, monoExt] do
      if let some d := getDeclCore? env ext m then
        if ← withEnv env d.isTemplateLike then return true
        if let .code c := d.value then
          if !d.noinlineAttr && c.sizeLe ({} : ConfigOptions).smallThreshold then return true
  return false

def shape (env : Environment) (n : Name) : CoreM (List UInt64) := do
  let mut out := []
  for m in [n, n ++ `_redArg] do
    for ext in [baseExt, monoExt] do
      if let some d := getDeclCore? env ext m then
        out := hash (← normalizeFVarIds { d with name := .anonymous }) :: out
  return out

def callShape (env : Environment) (n : Name) : CoreM String := do
  let one (m : Name) := match getSigCore? env impureSigExt m with
    | some a => s!"{a.type}{a.params.map fun p => (toString p.type, p.borrow)}{match UnreachableBranches.getFunctionSummary? env m with | some v => (repr v).pretty | none => ""}"
    | none => ""
  return one n ++ "/" ++ one (n ++ `_redArg)

def kind : ConstantInfo → Nat
  | .axiomInfo _ => 0 | .defnInfo _ => 1 | .thmInfo _ => 2 | .opaqueInfo _ => 3 | .quotInfo _ => 4 | .inductInfo _ => 5 | .ctorInfo _ => 6 | .recInfo _ => 7
def wordsOf (s : String) : Array String := (s.split fun c => !(isIdRest c)).toArray.map (·.toString)

structure Report where
  elabbed : Nat := 0
  checked : Nat := 0
  why : Array String := #[]

structure Marks where
  typed : NameSet := {}
  body : NameSet := {}
  code : NameSet := {}
  ran : NameSet := {}
  words : Std.HashSet String := {}
deriving Inhabited

def differ (old new : Node) (m : Marks) : IO Marks := do
  let a := old.added.foldl (fun (t : NameMap ConstantInfo) c => t.insert c.name c) {}
  let b := new.added.foldl (fun (t : NameMap ConstantInfo) c => t.insert c.name c) {}
  let mut m := m
  let word (inside : Name → Bool) (n : Name) (w : Std.HashSet String) := if n.isInternalDetail || inside n.getPrefix then w else match n with | .str _ s => w.insert s | _ => w
  for (n, x) in a do
    match b.find? n with
    | none => m := { m with typed := m.typed.insert n, words := word (fun p => a.contains p && !b.contains p) n m.words }
    | some y =>
      let ctors := match x, y with | .inductInfo i, .inductInfo j => i.ctors == j.ctors && i.ctors.all fun c => (a.find? c).map (·.type) == (b.find? c).map (·.type) | _, _ => true
      if kind x != kind y || x.levelParams != y.levelParams || x.type != y.type || !ctors then m := { m with typed := m.typed.insert n }
      else if x.value? (allowOpaque := true) != y.value? (allowOpaque := true) then
        if x.type.getForallBody.isSort then m := { m with typed := m.typed.insert n } else m := { m with body := m.body.insert n }
  for (n, _) in b do unless a.contains n do m := { m with words := word (fun p => b.contains p && !a.contains p) n m.words }
  let ctx : Core.Context := { fileName := "", fileMap := default }
  let inEnv {α} (env : Environment) (x : CoreM α) : IO α := return (← x.toIO ctx { env }).1
  let names := (old.added ++ new.added).map (·.name) ++ old.decls ++ new.decls
  let mut seen : NameSet := {}
  for n in names do
    if seen.contains n then continue
    seen := seen.insert n
    let ea := old.after.env; let eb := new.after.env
    if (← inEnv ea (callShape ea n)) != (← inEnv eb (callShape eb n)) then m := { m with code := m.code.insert n }; continue
    if (← inEnv ea (unfolds ea n)) || (← inEnv eb (unfolds eb n)) then
      if m.body.contains n || (← inEnv ea (shape ea n)) != (← inEnv eb (shape eb n)) then m := { m with code := m.code.insert n }
  if old.c != new.c then m := { m with ran := new.decls.foldl (·.insert ·) (old.decls.foldl (·.insert ·) m.ran) }
  return m

/-- 使う物の中身を隠しても、型検査に通るか -/
def isSealed (hiddenAll : Kernel.Environment) (n : Node) : Bool :=
  let k := n.added.foldl (hidden% Lean.Environment Lean.Kernel.Environment.add) hiddenAll
  n.added.all fun c => match c with
    | .defnInfo _ | .thmInfo _ | .opaqueInfo _ => match c.value? (allowOpaque := true) with
      | some v => match Kernel.check (.ofKernelEnv k) {} v with
        | .ok t => match Kernel.isDefEq (.ofKernelEnv k) {} t c.type with | .ok true => true | _ => false
        | .error _ => false
      | none => true
    | _ => true

def opaqueOf (c : ConstantInfo) : ConstantInfo := match c with
  | .defnInfo d => if d.type.getForallBody.isSort then c else .axiomInfo { d with isUnsafe := false }
  | c => c

partial def worldTypes (all : PersistentHashMap Name ConstantInfo) (todo : List Name) (seen : NameSet) : NameSet := match todo with
  | [] => seen
  | n :: todo => if seen.contains n then worldTypes all todo seen else match all.find? n with
    | none => worldTypes all todo seen
    | some c =>
      let next := match c with
        | .inductInfo i => i.ctors.foldl (fun l k => match all.find? k with | some k => k.type.getUsedConstants.toList ++ l | none => l) []
        | .defnInfo d => if d.type.getForallBody.isSort then d.value.getUsedConstants.toList else []
        | _ => []
      worldTypes all (next ++ todo) (seen.insert n)

def addTo [BEq α] [Hashable α] [BEq β] (m : Std.HashMap α (Array β)) (k : α) (v : β) : Std.HashMap α (Array β) :=
  m.alter k fun | none => some #[v] | some vs => some (if vs.back? == some v then vs else vs.push v)

def indexNode (st : State) (i : Nat) : State := Id.run do
  let n := st.nodes[i]!
  let mut { users, words, callers, .. } := st
  let st := { st with users := {}, words := {}, callers := {} }
  for u in n.uses do users := addTo users u i
  for w in wordsOf n.text do words := addTo words w i
  for (d, constant, calls) in n.calls do for c in calls do callers := addTo callers c (i, d, constant)
  return { st with users, words, callers }

def stampOf (n : Name) : IO IO.FS.SystemTime := return (← (pathOf n).metadata).modified

def indexAll (st : State) : IO State := do
  let mut st := st
  for i in [0:st.nodes.size] do
    st := indexNode st i
    st := { st with byFile := addTo st.byFile st.nodes[i]!.file i }
  for n in st.order do st := { st with seenAt := st.seenAt.insert n (← stampOf n) }
  return st

def ambient : List Name := [`Lean.classExtension, `Lean.Meta.defaultInstanceExtension]

unsafe def offered (plan : Plan) (n : Node) : Array Nat :=
  plan.carry.filterMap fun (p, how) =>
    let a := p.getState (asyncMode := .local) n.before.env; let b := p.getState (asyncMode := .local) n.after.env
    match how with
    | .scoped => some <| if same a b then 0 else
        (unsafeCast b : ScopedEnvExtension.StateStack NonScalar NonScalar NonScalar).newEntries.length - (unsafeCast a : ScopedEnvExtension.StateStack NonScalar NonScalar NonScalar).newEntries.length
    | .entries => if !ambient.contains p.name then none else some <| if same a b then 0 else
        (unsafeCast b : List EnvExtensionEntry × Unit).1.length - (unsafeCast a : List EnvExtensionEntry × Unit).1.length
    | _ => none

unsafe def aliasesOf (plan : Plan) (n : Node) : Array (Name × Name) :=
  plan.carry.foldl (init := #[]) fun out (p, _) => if p.name != `Lean.aliasExtension then out else
    let a := p.getState (asyncMode := .local) n.before.env; let b := p.getState (asyncMode := .local) n.after.env
    if same a b then out else (unsafeCast (newOf (unsafeCast b : List EnvExtensionEntry × Unit).1 (unsafeCast a : List EnvExtensionEntry × Unit).1) : List (Name × Name)).toArray

def modifiers (stx : Syntax) : String :=
  if !stx.isOfKind ``Parser.Command.declaration then "" else
    let one (s : Syntax) := (s.reprint.getD "").trimAscii.toString
    one stx[0] ++ if stx[1].isOfKind ``Parser.Command.instance then one stx[1][0] ++ one stx[1][2] else ""

def isLocal (stx : Syntax) : Bool := (stx.find? (·.isOfKind ``Parser.Term.local)).isSome

def scopeOf (st : Command.State) : String :=
  String.join (st.scopes.map fun s => s!"{s.header}|{s.currNamespace}|{s.openDecls.map toString}|{s.varDecls.map (·.raw.reprint)}|{s.levelNames}|{s.opts}|{s.isNoncomputable}|{s.isPublic}|{s.isMeta};")

def aboutLean (c : ConstantInfo) : Bool := c.type.getUsedConstants.any fun n => n.getRoot == `Lean

inductive Reach | named | file | all

unsafe def reachOf (plan : Plan) (old new : Node) : Reach :=
  let a := offered plan old; let b := offered plan new
  let offers := a.any (· > 0) || b.any (· > 0)
  let shapes := new.added.any (· matches .inductInfo _)
  let retyped := new.added.any fun c => match old.added.find? (·.name == c.name) with
    | none => Meta.isInstanceCore new.after.env c.name
    | some o => (o.type != c.type && (Meta.isInstanceCore new.after.env c.name || (!shapes && c matches .thmInfo _))) || (aboutLean c && o.value? != c.value?)
  if a != b || isLocal old.stx || isLocal new.stx || (offers && (retyped || new.added.isEmpty || modifiers old.stx != modifiers new.stx)) then .all
  else if scopeOf old.before != scopeOf old.after || scopeOf new.before != scopeOf new.after then .file
  else .named

unsafe def update (st : State) : IO (State × Json) := do
  let clock ← IO.mkRef (#[] : Array (String × Nat))
  let t0 ← IO.monoNanosNow
  let intact := st
  let mut st := { st with epoch := st.epoch + 1 }
  let mut marks : Marks := {}
  let mut touched : Array Nat := #[]
  let mut why : Array String := #[]
  let mut must : Std.HashSet Nat := {}
  let mut edited : Std.HashMap Nat (Syntax × Parser.InputContext × String × Nat) := {}
  for n in st.order do
    let stamp ← stampOf n
    if st.seenAt[n]? == some stamp then continue
    st := { st with seenAt := st.seenAt.insert n stamp }
    let old := (st.texts.find? n).get!
    let new ← IO.FS.readFile (pathOf n)
    if old == new then continue
    let a := old.toUTF8; let b := new.toUTF8
    let mut p := 0
    while p < a.size && p < b.size && a[p]! == b[p]! do p := p + 1
    let mut q := 0
    while q < a.size - p && q < b.size - p && a[a.size - 1 - q]! == b[b.size - 1 - q]! do q := q + 1
    let mine := st.byFile[n]!
    let hit := mine.filter fun i => let x := st.nodes[i]!; x.start + x.text.utf8ByteSize ≥ p && x.start ≤ a.size - q
    let ictx := Parser.mkInputContext new n.toString
    let mut pos := st.nodes[hit[0]!]!.start
    for i in hit do
      let (stx, stop, msgs) ← timed clock "parse" (do return parseOne ictx st.nodes[i]!.before pos)
      if msgs.hasErrors then return (st, Json.mkObj [("ok", false), ("text", "syntax")])
      let text := String.Pos.Raw.extract new ⟨pos⟩ ⟨stop⟩
      if text != st.nodes[i]!.text then must := must.insert i; edited := edited.insert i (stx, ictx, text, pos)
      pos := stop
    let shift (x : Nat) : Nat := x + b.size - a.size
    for i in mine do if i > hit.back! then st := { st with nodes := st.nodes.modify i fun x => { x with start := shift x.start } }
    st := { st with texts := st.texts.insert n new }
  let mut checked := 0
  let mut verify : Array Nat := #[]
  let mut bodies : NameSet := {}
  let mut broad : Option Nat := none
  let mut shaken : Std.HashSet Nat := {}
  let mut todo : Std.TreeSet Nat compare := must.fold (fun t i => t.insert i) Std.TreeSet.empty
  repeat
    while !todo.isEmpty do
      let i := todo.min!
      todo := todo.erase i
      let node := st.nodes[i]!
      let mut reason := if must.contains i then some (if edited.contains i then "直した" else "核の検査に通らない") else none
      if reason.isNone && !(marks.typed.isEmpty && marks.code.isEmpty && marks.words.isEmpty) then
        if let some n := node.uses.find? marks.typed.contains then reason := some s!"型 {n}"
        else if let some n := node.uses.find? marks.code.contains then reason := some s!"展開 {n}"
        else if !marks.words.isEmpty then if let some w := (wordsOf node.text).find? marks.words.contains then reason := some s!"名前 {w}"
      if broad.any (· < i) then reason := some "前の宣言が広く効く"
      else if reason.isNone && shaken.contains i then reason := some "ファイルの文脈"
      if let some r := reason then
        why := why.push s!"{node.file}: {((node.text.splitOn "\n").find? (fun l => !l.trimAscii.toString.startsWith "/--" && !l.isEmpty)).getD "" |>.take 40} ← {r}"
        let anew := broad.any (· < i) || shaken.contains i
        let env ← if broad.any (· < i) then pure st.nodes[i-1]!.after.env else timed clock "rebase" (IO.lazyPure fun _ => rebase st i node.epoch node.before.env)
        let before := { node.before with env }
        let before := if anew && i > 0 && st.nodes[i-1]!.file == node.file then { before with scopes := st.nodes[i-1]!.after.scopes } else before
        if anew then
          let ictx := Parser.mkInputContext (st.texts.find? node.file).get! node.file.toString
          let start := st.nodes[i]!.start
          let text := (edited[i]?.map (·.2.2.1)).getD node.text
          let (stx, stop, msgs) ← timed clock "parse" (do return parseOne ictx { before with env := before.env.setMainModule node.file } start)
          if msgs.hasErrors || stop != start + text.utf8ByteSize then return (intact, Json.mkObj [("ok", false), ("text", "構文か区切りが変わった"), ("why", toJson why)])
          edited := edited.insert i (stx, ictx, text, start)
        let (stx, ictx, text, pos) := edited.getD i (node.stx, Parser.mkInputContext "" "", node.text, node.start)
        match ← elabNode clock node.file ictx stx pos text before node.id with
        | .error e => return (intact, Json.mkObj [("ok", false), ("text", e), ("why", toJson why)])
        | .ok new =>
          let new := { new with epoch := st.epoch }
          marks ← timed clock "compare" (differ node new marks)
          if must.contains i || anew then
            if modifiers node.stx != modifiers new.stx then marks := { marks with typed := new.added.foldl (·.insert ·.name) marks.typed }
            let gone := aliasesOf st.plan node; let come := aliasesOf st.plan new
            for (short, _) in gone.filter (!come.contains ·) ++ come.filter (!gone.contains ·) do
              if let .str _ w := short then marks := { marks with words := marks.words.insert w }
            match if broad.any (· < i) then .named else reachOf st.plan node new with
            | .all => broad := some i; for j in [i+1:st.nodes.size] do todo := todo.insert j
            | .file => for j in st.byFile[node.file]! do if j > i then shaken := shaken.insert j; todo := todo.insert j
            | .named => pure ()
          st := { st with nodes := st.nodes.set! i new, patches := (st.patches.filter (·.1 != i)).push (i, st.epoch, deltaOf st.plan new.before.env new.after.env new.added) }
          st := { st with patches := st.patches.qsort (·.1 < ·.1) }
          touched := touched.push i
        for n in marks.typed do for u in st.users.getD n #[] do if u > i then todo := todo.insert u
        for n in marks.code do for u in st.users.getD n #[] do if u > i then todo := todo.insert u
        for w in marks.words do for u in st.words.getD w #[] do if u > i then todo := todo.insert u
    verify := #[]
    bodies := {}
    let mut front := marks.body.toArray
    let mut met : Std.HashSet Nat := touched.foldl (·.insert ·) {}
    while !front.isEmpty do
      let n := front.back!
      front := front.pop
      for u in st.users.getD n #[] do
        if met.contains u then continue
        met := met.insert u
        let node := st.nodes[u]!
        if node.sealed? != some true then verify := verify.push u
        for c in node.added do if !bodies.contains c.name then bodies := bodies.insert c.name; front := front.push c.name
    -- 中身の変わった物に届き、封のできていない所だけを、核で確かめる
    for i in verify do
      let node := st.nodes[i]!
      checked := checked + 1
      let ok ← timed clock "kernel" do
        let k ← IO.lazyPure fun _ => kernelOf (rebase st i node.epoch node.after.env)
        IO.lazyPure fun _ => node.added.all fun c => match c with
          | .defnInfo _ | .thmInfo _ | .opaqueInfo _ => match c.value? (allowOpaque := true) with
            | some v => match Kernel.check (.ofKernelEnv k) {} v with
              | .ok t => match Kernel.isDefEq (.ofKernelEnv k) {} t c.type with | .ok true => true | _ => false
              | .error _ => false
            | none => true
          | _ => true
      unless ok do must := must.insert i; todo := todo.insert i
    if todo.isEmpty then break
  -- 計算済みの定数は、届く所だけ作り直す
  let mut again : Array Nat := #[]
  let mut ran := marks.ran
  timed clock "reinit" do pure ()
  let mut wave := ran.toArray
  while !wave.isEmpty do
    let n := wave.back!
    wave := wave.pop
    for (i, d, constant) in st.callers.getD n #[] do
      if ran.contains d then continue
      ran := ran.insert d; wave := wave.push d
      if constant && !touched.contains i && !again.contains i then again := again.push i
  if let some b := broad then st := { st with patches := st.patches.filter (·.1 ≤ b) }
  let hiddenAll := touched.foldl (fun k i => st.nodes[i]!.added.foldl (fun k c => (hidden% Lean.Environment Lean.Kernel.Environment.add) k (opaqueOf c)) k) st.hiddenAll
  st := { st with hiddenAll }
  for i in touched do
    let sealed ← timed clock "seal" (IO.lazyPure fun _ => isSealed hiddenAll st.nodes[i]!)
    st := { st with nodes := st.nodes.modify i fun n => { n with sealed? := some sealed } }
    st := indexNode st i
  let emitted := (touched ++ again).qsort (· < ·)
  let total := (← IO.monoNanosNow) - t0
  return (st, Json.mkObj [("ok", true), ("total", toJson (total / 1000)), ("elabbed", touched.size), ("kernel", checked), ("reinit", again.size), ("nodes", st.nodes.size),
    ("restart", marks.typed.any st.worlds.contains),
    ("typed", toJson (marks.typed.toList.map toString)), ("why", toJson why), ("us", Json.mkObj ((← clock.get).toList.map fun (w, n) => (w, toJson (n / 1000)))),
    ("chunks", toJson (emitted.map fun i => Json.mkObj [("id", st.nodes[i]!.id), ("c", st.nodes[i]!.c)]))])
end P

open P in
unsafe def main : IO Unit := do
  let some home := (← IO.appPath).parent >>= (·.parent) | throw (.userError "lean")
  initSearchPath home
  enableInitializersExecution
  let stdin ← IO.getStdin; let stdout ← IO.getStdout
  let base ← importModules (loadExts := true) #[{ module := `Init }, { module := `Igata }] {} (trustLevel := 0)
  let mut st ← load { base, plan := ← mkPlan, hiddenAll := kernelOf base }
  let last := st.nodes.back!.after.env
  let t ← IO.monoMsNow
  let hiddenAll := (locals last).foldl (init := kernelOf last) fun k _ c => (hidden% Lean.Environment Lean.Kernel.Environment.add) k (opaqueOf c)
  st := { st with hiddenAll, worlds := worldTypes (locals last) [`Game.World] {} }
  st := { st with nodes := st.nodes.map fun n => { n with sealed? := some (isSealed hiddenAll n) } }
  st ← indexAll st
  let open_ := st.nodes.filter (·.sealed? == some false)
  stdout.putStrLn (Json.mkObj [("nodes", st.nodes.size), ("open", open_.size), ("names", toJson (open_.map fun n => (n.text.take 60).toString)), ("sealMs", (← IO.monoMsNow) - t),
    ("chunks", toJson (st.nodes.map fun n => Json.mkObj [("id", n.id), ("file", n.file.toString), ("c", n.c)]))]).compress
  stdout.flush
  repeat
    let line ← stdin.getLine
    if line.isEmpty then break
    let (s, j) ← update st
    st := s
    stdout.putStrLn j.compress; stdout.flush
