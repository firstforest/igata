import Lean
import Igata
import Inside
import Gives
open Lean Elab Compiler.LCNF Inside

namespace Serve

structure Source where
  name : Name
  text : String
  imports : Array Name
  mistakes : Array (Position × String) := #[]
deriving Inhabited

def pathOf (n : Name) : System.FilePath := s!"{n.getPrefix}/{n.getString!}.lean"

def readSource (known : Std.HashMap Name Source) (n : Name) : IO Source := do
  let text := (← IO.FS.readFile (pathOf n)).crlfToLf
  if let some s := known[n]? then if s.text == text then return s
  let (header, _, log) ← Parser.parseHeader (Parser.mkInputContext text (pathOf n).toString)
  let mistakes ← (log.toArray.filter (·.severity matches .error)).mapM fun m => return (m.pos, (← m.data.toString).trimAscii.toString)
  if !mistakes.isEmpty then return { name := n, text, imports := #[], mistakes }
  return { name := n, text, imports := (HeaderSyntax.imports header).map (·.module) }

structure Note where
  linesBelowStart : Int
  column : Nat
  severity : String
  text : String

structure Nameless where
  requiredWith : Option Name
  linesBelowStart : Int
  column : Nat
  name : Name

structure Part where
  id : Nat
  label : String
  file : Name
  start : Nat
  text : String
  after : Command.State
  tick : Nat
  added : Array ConstantInfo := #[]
  uses : Array Name := #[]
  words : Array String := #[]
  decls : Array Name := #[]
  code : String := ""
  notes : Array Note := #[]
  nameless : Array Nameless := #[]
  knobs : Array Igata.Model.KnobInfo := #[]
  roles : Array Igata.Model.RoleInfo := #[]
  painted : Array Igata.Model.ThemeInfo := #[]
  drawn : Array Igata.Model.PictureInfo := #[]
  offers : Array Nat := #[]
  aliases : Array (Name × Name) := #[]
  traits : String := ""
  joins : Array (Name × String) := #[]
  modifiers : String := ""
  isAmbient : Bool := false
  scope : Option String := none
  bodyFree : Bool := false

def Part.stop (p : Part) : Nat := p.start + p.text.utf8ByteSize
def Part.failed (p : Part) : Bool := p.notes.any (·.severity == "error")
def Part.names (p : Part) : Array Name := p.added.map (·.name)

def placeOf (env : Environment) : Name → Position
  | .anonymous => ⟨0, 0⟩
  | n@(.str p _) | n@(.num p _) => ((declRangeExt.find? env n).map (·.range.pos)).getD (placeOf env p)

def trespasses (module : Name) (before env : Environment) (added : Array ConstantInfo) : Array (Position × String) := Id.run do
  let mut out := #[]
  for c in added do
    if c.isTheorem || Meta.isMatcherCore env c.name then continue
    let some v := c.value? (allowOpaque := true) | continue
    for used in v.getUsedConstants do
      if !(env.isConstructor used || env.isProjectionFn used) || !isPrivateName used || !before.constants.map₂.contains used || mkPrivateNameCore module (privateToUserName used) == used then continue
      let what := match env.find? used with
        | some (.ctorInfo i) => s!"{i.induct} をじかに作るか、分解しています。{i.induct} のあるファイルの関数か遷移を使います。"
        | _ => s!"ほかのファイルの private なフィールド {privateToUserName used} を使っています。"
      out := out.push (placeOf env c.name, s!"{privateToUserName c.name} が、{what}")
  return out

def typesClosedToGames : List Name := [`Igata.Crowd, `Igata.Ref, `Igata.Crowd.Remap, `Igata.Grid, `Igata.Input]

def opensClosedType (env : Environment) (n : Name) : Bool :=
  typesClosedToGames.contains n.getPrefix && (env.isConstructor n || env.isProjectionFn n || isCasesOnRecursor env n || isRecOnRecursor env n || n.getString! == "rec")

def modulesOfLookAndSound : List Name := [`Igata.Draw, `Igata.Spray, `Igata.Ui, `Igata.Sound, `Igata.Music]

def moduleOf? (env : Environment) (n : Name) : Option Name := (env.getModuleIdxFor? n).bind (env.header.moduleNames[·.toNat]?)

def panics (n : Name) : Bool :=
  [``panic, ``panicCore, ``panicWithPos, ``panicWithPosWithDecl].contains n || match n with | .str _ s => s.endsWith "!" | _ => false

def writtenEscape? (stx : Syntax) : Option (Syntax × String) :=
  [(``Parser.Command.partial, "partial"), (``Parser.Command.unsafe, "unsafe"), (``Parser.Term.unsafe, "unsafe"), (``Parser.Attr.extern, "extern"), (`implemented_by, "implemented_by")].findSome? fun (kind, word) =>
    (stx.find? fun s => s.isOfKind kind || s.isIdent && s.getId == kind).map (·, s!"`{word}` を使っています。型かモデルを直します。")

partial def builds (ctors : Array Name) (e : Expr) : MetaM Bool := do
  if !e.getUsedConstants.any ctors.contains then return false
  if (← Meta.isProof e) || (← Meta.isTypeFormer e) then return false
  match e with
  | .const n _ => return ctors.contains n
  | .lam n t b i => Meta.withLocalDecl n i t fun x => builds ctors (b.instantiate1 x)
  | .letE n t v b _ => return (← builds ctors v) || (← Meta.withLetDecl n t v fun x => builds ctors (b.instantiate1 x))
  | .mdata _ e | .proj _ _ e => builds ctors e
  | .app .. => e.withApp fun f args => return (← builds ctors f) || (← args.anyM (builds ctors))
  | _ => return false

def escapes (map : FileMap) (stx : Syntax) (sorried : Option Position) (before env : Environment) (added : Array ConstantInfo) : IO (Array (Position × String)) := do
  if let some (at_, what) := writtenEscape? stx then return #[(map.toPosition (at_.getPos?.getD 0), what)]
  let sorry_ := "`sorry` を使っています。型かモデルを直します。"
  if let some place := sorried then return #[(place, sorry_)]
  let mut out := #[]
  let ctors := (Igata.Model.machines before).flatMap (·.states) |>.flatMap fun s => match env.find? s with
    | some (.inductInfo i) => i.ctors.toArray.push (s ++ `ofNat)
    | _ => #[]
  let derived (n : Name) : Bool := stx.isOfKind ``Parser.Command.deriving && ctors.contains n
  for c in added do
    let mut whats := if c matches .axiomInfo _ then #["証明の無い公理を足しています。"] else #[]
    let body := (c.value? (allowOpaque := true)).getD c.type
    let value := body.getUsedConstants
    if value.contains ``sorryAx || c.type.getUsedConstants.contains ``sorryAx then whats := whats.push sorry_
    unless c.isTheorem do
      for used in value do
        if panics used && (moduleOf? env used).isSome then whats := whats.push s!"`{used}` を使っています。無い時や範囲の外の扱いを、型で書きます。"
        if opensClosedType env used then whats := whats.push s!"エンジンの内側の `{used}` を使っています。`{used.getPrefix}` の関数を使います。"
      let theirs := ctors.filter fun ctor => value.contains ctor && !added.any (·.name == ctor)
      unless theirs.isEmpty || derived c.name || Meta.isMatcherCore env c.name do
        let (built, _) ← ((theirs.filterM fun ctor => builds #[ctor] body).run').toIO { fileName := "<escapes>", fileMap := default } { env }
        whats := whats ++ (built.map (privateToUserName · |>.getPrefix)).toList.eraseDups.toArray.map fun state => s!"状態 {state} をじかに作っています。`entry` か `transition` を使います。"
    let user := privateToUserName c.name
    out := out ++ whats.map fun what => (placeOf env c.name, s!"{if Meta.isMatcherCore env c.name then user.getPrefix else user} が、{what}")
  return out

def parentsOf (env : Environment) (n : Name) : Array Name :=
  if isStructure env n then (getStructureParentInfo env n).map fun (p : StructureParentInfo) => p.structName else #[]

partial def fieldsOfParents (env : Environment) (n : Name) : Array Name :=
  (parentsOf env n).flatMap fun p => getStructureFields env p ++ fieldsOfParents env p

def namelessIn (before env : Environment) (added : Array ConstantInfo) : IO (Array (Option Name × Name)) := do
  let newOf {α : Type} (all : Environment → Array α) : Array α := (all env).extract (all before).size
  let fieldsIn (n : Name) : Array Name := if !isStructure env n then #[] else
    let given := (((Igata.Model.holders env).find? (·.1 == n)).map (·.2)).getD #[] |>.flatMap fun t => (((Igata.Model.traits env).find? (·.name == t)).map (·.fields)).getD #[]
    let inherited := fieldsOfParents env n
    (getStructureFields env n).filter (fun f => !given.contains f && !inherited.contains f && (isSubobjectField? env n f).isNone) |>.map (n ++ ·)
  let machines := newOf Igata.Model.machines
  let mut wanted : Array (Option Name × Name) := #[]
  for m in machines do wanted := wanted ++ (#[m.name] ++ m.states ++ m.transitions.flatMap (·.arrivals.map (·.2))).map (none, ·)
  for t in newOf Igata.Model.traits do
    wanted := wanted ++ (#[t.name] ++ t.fields.map (t.name ++ `Self ++ ·) ++ t.actions.map (t.name ++ ·.name)).map (none, ·)
  for c in added do
    let .inductInfo i := c | continue
    if Igata.Model.isTuning env i.name then wanted := wanted ++ (fieldsIn i.name).map (none, ·)
    else if machines.any (·.name == i.name) then continue
    else
      let parts := if isStructure env i.name then fieldsIn i.name else i.ctors.toArray
      wanted := wanted ++ (#[i.name] ++ parts).map (some i.name, ·)
  let mut out := #[]
  for (owner, n) in wanted do
    if (← findDocString? env n).isNone && !out.any (·.2 == n) then out := out.push (owner, n)
  return out

def usesOf (c : ConstantInfo) : Array Name :=
  match c.value? (allowOpaque := true) with
  | some v => c.type.getUsedConstants ++ v.getUsedConstants
  | none => match c with
    | .inductInfo i => c.type.getUsedConstants ++ i.ctors.toArray
    | _ => c.type.getUsedConstants

def wordsOf (source : String) : Array String :=
  (source.split fun c => !(isIdRest c)).toArray.map (·.toString)

def scopeOf (st : Command.State) : String :=
  String.join (st.scopes.map fun s => s!"{s.header}|{s.currNamespace}|{s.openDecls.map toString}|{s.varDecls.map (·.raw.reprint)}|{s.levelNames}|{s.opts}|{s.isNoncomputable}|{s.isPublic}|{s.isMeta}|{s.includedVars.length}|{s.omittedVars.length}|{s.attrs.map (·.raw.reprint)};")

def modifiers (stx : Syntax) : String :=
  if !stx.isOfKind ``Parser.Command.declaration then "" else
    let one (s : Syntax) := (s.reprint.getD "").trimAscii.toString
    one stx[0] ++ if stx[1].isOfKind ``Parser.Command.instance then one stx[1][0] ++ one stx[1][2] else ""

def isAmbient (stx : Syntax) : Bool :=
  stx.isOfKind ``Parser.Command.attribute || (stx.find? (·.isOfKind ``Parser.Term.local)).isSome

partial def constantsWritten (st : Command.State) (stx : Syntax) : Array Name :=
  let sc := st.scopes.head!
  let rec go (stx : Syntax) (out : Array Name) : Array Name := match stx with
    | .ident _ _ n _ => (ResolveName.resolveGlobalName st.env sc.opts sc.currNamespace sc.openDecls n).foldl (fun out (c, _) => out.push c) out
    | .node _ _ args => args.foldl (fun out a => go a out) out
    | _ => out
  go stx #[]

def options : Options := (Elab.async.set {} false).set `linter.all false

def opening (env : Environment) (file : Name) (messages : MessageLog := {}) : Command.State :=
  { Command.mkState (env.setMainModule file) messages options with infoState.enabled := false }

def parse (ictx : Parser.InputContext) (st : Command.State) (at_ : Parser.ModuleParserState) : Syntax × Parser.ModuleParserState × MessageLog :=
  let sc := st.scopes.head!
  Parser.parseCommand ictx { env := st.env, options := sc.opts, currNamespace := sc.currNamespace, openDecls := sc.openDecls } at_ {}

def resumeAt (pos : Nat) : Parser.ModuleParserState := { pos := ⟨pos⟩, leadingStartPos? := none }

def severityOf : MessageSeverity → String
  | .error => "error" | .warning => "warning" | .information => "info"

unsafe def elaborate (plan : Plan) (file : Name) (ictx : Parser.InputContext) (stx : Syntax) (parsed : MessageLog) (start stop : Nat) (before : Command.State) (id : Nat) (label : String) (tick : Nat) : IO Part := do
  let env := fresh before.env file
  let auxDeclNGen := .ofPrefix (mkPrivateName env (.mkSimple s!"part_{label}"))
  let before := { before with env, auxDeclNGen, messages := {}, ngen := {} }
  let ctx : Command.Context := { fileName := file.toString, fileMap := ictx.fileMap, cmdPos := ⟨start⟩, snap? := none, cancelTk? := none }
  let after ← match ← ((Lean.Elab.withLogging (Command.elabCommandTopLevel stx)).run ctx |>.run before).toIO' with
    | .ok (_, s) => pure s
    | .error _ => throw (.userError s!"{file}: 検査を続けられない")
  let text := String.Pos.Raw.extract ictx.inputString ⟨start⟩ ⟨stop⟩
  let line := (ictx.fileMap.toPosition ⟨start⟩).line
  let messages := parsed ++ after.messages
  let mut notes ← messages.toArray.mapM fun m => do
    let said := (← m.data.toString).trimAscii.toString
    return Note.mk (m.pos.line - line) m.pos.column (severityOf m.severity) said
  let added := PersistentHashMap.foldlNewEntries (fun (out : Array ConstantInfo) _ c => out.push c) (locals after.env) (locals before.env) #[]
  let failed := messages.hasErrors
  if !failed then for (place, text) in trespasses file before.env after.env added ++ (← escapes ictx.fileMap stx ((messages.toArray.find? (·.data.hasTag (· == `hasSorry))).map (·.pos)) before.env after.env added) do
    notes := notes.push ⟨place.line - line, place.column, "error", text⟩
  let nameless := (← namelessIn before.env after.env added).map fun (owner, n) =>
    let place := placeOf after.env n
    { requiredWith := owner, linesBelowStart := place.line - line, column := place.column, name := n }
  let decls := (generated after.env).toArray.map (·.1)
  let known := (Igata.Model.traits before.env).size
  let opened := Igata.Model.stagesSince before.env after.env
  let joined := Igata.Model.systemsSince before.env after.env
  return {
    id, label, file, start, text, tick, added, decls, notes, nameless, after := { after with messages := {} },
    uses := (if added.isEmpty then constantsWritten after stx else added.flatMap usesOf).foldl (fun (s : NameSet) n => s.insert n) {} |>.toArray,
    words := (wordsOf text).foldl (fun (s : Std.HashSet String) w => s.insert w) {} |>.toArray,
    code := ← if failed || decls.isEmpty then pure "" else emitPart (.str `Part label) after.env decls,
    knobs := (Igata.Model.knobs after.env).extract (Igata.Model.knobs before.env).size,
    roles := (Igata.Model.rolesOf after.env).extract (Igata.Model.rolesOf before.env).size,
    painted := (Igata.Model.themesOf after.env).extract (Igata.Model.themesOf before.env).size,
    drawn := (Igata.Model.picturesOf after.env).extract (Igata.Model.picturesOf before.env).size,
    offers := offers plan before.env after.env, aliases := newAliases before.env after.env,
    traits := toString (repr ((Igata.Model.traits after.env).extract known)),
    joins := opened.map (fun x => (x.name, (x.gathers.map fun (takes, gives) => s!"{takes} {gives}").getD "")) ++ joined.map fun x => (x.goal, x.name.toString),
    modifiers := modifiers stx, isAmbient := isAmbient stx || !(strangers plan before.env after.env).isEmpty, scope := if scopeOf before == scopeOf after then none else some (scopeOf after) }

def isGame (env : Environment) (n : Name) : Bool := (env.getModuleIdxFor? n).isNone && (env.find? n).isSome

def label (env : Environment) (n : Name) : IO (Option String) := do
  let some d ← findDocString? env n | return none
  return some (Igata.Model.labelOf d)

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
    else if n == `Igata.Trail then holds env "many" args[1]!
    else if n == `Igata.Records then holds env "many" args[0]!
    else if n == `Igata.Ref then #[(`Igata.Ref, "ref")]
    else if isGame env n then
      if let some (.defnInfo d) := env.find? n then
        if d.type.isSort then holds env how d.value else #[(n, how)]
      else #[(n, how)] ++ (args.filter (·.isLambda)).flatMap (holds env how ·.bindingBody!)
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

def knobsJson (knobs : Array Igata.Model.KnobInfo) : Json := toJson (knobs.map fun k => Json.mkObj [("name", k.name), ("label", k.label), ("lo", toJson k.lo), ("hi", toJson k.hi), ("default", toJson k.default)])

def paletteJson (roles : Array Igata.Model.RoleInfo) (painted : Array Igata.Model.ThemeInfo) : Json := Json.mkObj [
  ("roles", toJson (roles.map fun r => Json.mkObj [("name", r.name), ("label", r.label)])),
  ("themes", toJson (painted.map fun t => Json.mkObj [("name", t.name), ("label", t.label), ("colors", toJson t.colors)]))]

def picturesJson (drawn : Array Igata.Model.PictureInfo) : Json := toJson (drawn.map fun p => Json.mkObj [("name", p.name), ("label", p.label), ("orShapes", p.orShapes)])

def giftsJson (env : Environment) (rule : Igata.Model.SystemInfo) : IO Json := do
  let ctx : Core.Context := { fileName := "<model>", fileMap := default }
  let gifts ← try Prod.fst <$> ((Gives.giftsOf rule).run').toIO ctx { env } catch _ => pure Gives.unread
  let named (n : Name) : IO (List (String × Json)) := return [("name", n.toString), ("label", toJson (← label env n))]
  return toJson (← gifts.mapM fun g => do
    let parts ← g.parts.mapM fun part => part.mapM (·.mapM fun c => return Json.mkObj ((← named c.name) ++ [("value", toJson c.value)]))
    return Json.mkObj [("maker", toJson (← g.maker.mapM fun n => return Json.mkObj (← named n))), ("parts", toJson parts)])

def actionsJson (env : Environment) : IO Json := do
  let listed := match env.find? `Game.Action.listed with
    | some (.defnInfo d) => match d.value.getLambdaBody with | .lit (.strVal s) => s | _ => ""
    | _ => ""
  let lines := (listed.splitOn "\n").map (·.splitOn "\t")
  let inputs (action : String) : List String := (lines.findSome? fun
    | name :: _ :: written :: _ => if name == action || name == action ++ ".left" then some (written.splitOn " ") else none
    | _ => none).getD []
  return toJson ((← fieldsOf env `Game `Game.Action.mk (some `Game.Action)).map fun f => (fieldJson f).setObjVal! "inputs" (toJson (inputs f.name)))

def modelJson (env : Environment) : IO Json := do
  let ms := (Igata.Model.machines env)
  let machines ← ms.mapM fun m => do
    let states ← m.states.mapM fun s => return Json.mkObj [("name", s.toString), ("label", toJson (← label env s))]
    let trans ← m.transitions.mapM fun t => do return Json.mkObj [("name", t.name.toString),
      ("from", toJson (match t.source with | .nowhere => none | .state s => some s.toString | .anyState => some m.name.toString)), ("to", toJson (← t.arrivals.mapM fun (target, named) => return Json.mkObj [("state", toJson (target.map (·.toString))), ("name", named.toString), ("label", toJson (← label env named))]))]
    return Json.mkObj [("name", m.name.toString), ("label", toJson (← label env m.name)), ("states", toJson states), ("transitions", toJson trans)]
  let types ← typesFrom env `Game [`Game.World] {} #[]
  let stages ← (Igata.Model.stages env).mapM fun s => do
    let systems ← ((Igata.Model.systems env).filter (·.goal == s.name)).mapM fun x => return Json.mkObj [("name", x.name.toString), ("label", toJson (← label env x.name)), ("reads", toJson (x.reads.map (·.label))), ("gives", ← giftsJson env x)]
    return Json.mkObj [("name", s.name.toString), ("label", toJson s.label), ("systems", toJson systems)]
  let flows := (Igata.Model.flows env).map fun f => Json.mkObj [("name", f.name.toString), ("label", toJson f.label), ("stages", toJson (f.stages.map (·.toString))),
    ("handovers", toJson (f.handovers.map fun h => Json.mkObj [("from", toJson (h.giver.map (·.toString))), ("to", toJson (h.taker.map (·.toString))), ("type", h.type)]))]
  let traits ← (Igata.Model.traits env).mapM fun t => do
    let deeds ← t.actions.mapM fun a => return Json.mkObj [("name", a.name.toString), ("label", toJson (← label env (t.name ++ a.name)))]
    let fields ← fieldsOf env `Game (t.name ++ `Self ++ `mk) (some (t.name ++ `Self))
    return Json.mkObj [("name", t.name.toString), ("label", toJson (← label env t.name)), ("fields", toJson (fields.map fieldJson)), ("actions", toJson deeds)]
  return Json.mkObj [("machines", toJson machines), ("types", toJson types), ("traits", toJson traits), ("stages", toJson stages), ("flows", toJson flows), ("actions", ← actionsJson env), ("knobs", knobsJson (Igata.Model.knobs env)), ("palette", paletteJson (Igata.Model.rolesOf env) (Igata.Model.themesOf env)), ("pictures", picturesJson (Igata.Model.picturesOf env))]

def contract : List (Name × String) := [
  (`Game.init, "UInt32 → Game.World"),
  (`Game.step, "Game.Tuning → Game.World → Igata.Input → Game.World × Array Game.Cue"),
  (`Game.look, "Game.Tuning → Game.World → FloatArray"),
  (`Game.heard, "Array Game.Cue → FloatArray"),
  (`Game.dump, "Game.World → String"),
  (`Game.Action.listed, "Unit → String")]

def testContract : List (Name × String) := [
  (`Test.scenario, "Game.Tuning → UInt32 → String"),
  (`Test.broken, "Game.Tuning → Game.World → Game.World → Array Game.Cue → String")]

def checkContract (contract : List (Name × String)) (env : Environment) : IO (Array String) := do
  let mut out := #[]
  for (n, ty) in contract do
    if (env.find? n).isNone then out := out.push s!"`{n} : {ty}` が見つからない"; continue
    let act : MetaM Bool := do
      let .ok stx := Parser.runParserCategory (← getEnv) `term ty | return false
      let want ← Term.TermElabM.run' (Term.elabType stx)
      Meta.isDefEq want (← getConstInfo n).type
    let (ok, _) ← (Meta.MetaM.run' act).toIO { fileName := "<contract>", fileMap := default } { env }
    unless ok do out := out.push s!"`{n}` の型は `{ty}` でないといけない"
  return out

def kind : ConstantInfo → Nat
  | .axiomInfo _ => 0 | .defnInfo _ => 1 | .thmInfo _ => 2 | .opaqueInfo _ => 3
  | .quotInfo _ => 4 | .inductInfo _ => 5 | .ctorInfo _ => 6 | .recInfo _ => 7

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

structure Marks where
  typed : NameSet := {}
  body : NameSet := {}
  code : NameSet := {}
  words : Std.HashSet String := {}
deriving Inhabited

def Marks.isEmpty (m : Marks) : Bool := m.typed.isEmpty && m.body.isEmpty && m.code.isEmpty && m.words.isEmpty
def Marks.union (a b : Marks) : Marks :=
  let join (x y : NameSet) := y.foldl (·.insert ·) x
  { typed := join a.typed b.typed, body := join a.body b.body, code := join a.code b.code, words := b.words.fold (·.insert ·) a.words }

def differ (old new : Part) : IO Marks := do
  let a := old.added.foldl (fun (t : NameMap ConstantInfo) c => t.insert c.name c) {}
  let b := new.added.foldl (fun (t : NameMap ConstantInfo) c => t.insert c.name c) {}
  let mut m : Marks := {}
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
  for n in names do
    if !m.body.contains n && !m.typed.contains n then continue
    if let .str (.str owner _) role := n then
      if role == "_default" || role == "_inherited_default" then
        if let some (.inductInfo i) := new.after.env.find? owner then m := { m with typed := i.ctors.foldl (·.insert ·) m.typed }
  if old.modifiers != new.modifiers then m := { m with typed := new.names.foldl (·.insert ·) m.typed }
  for (short, _) in old.aliases.filter (!new.aliases.contains ·) ++ new.aliases.filter (!old.aliases.contains ·) do
    if let .str _ w := short then m := { m with words := m.words.insert w }
  if old.joins != new.joins then for (goal, _) in old.joins ++ new.joins do
    if let .str _ w := goal then m := { m with words := m.words.insert w }
  return m

def Part.goals (p : Part) : Array Name := p.joins.map (·.1)

def loss (p : Part) : Marks :=
  { typed := p.names.foldl (·.insert ·) {}, words := (p.names ++ p.goals ++ p.aliases.map (·.1)).foldl (fun w n => match n with | .str _ s => w.insert s | _ => w) {} }

def gain (p : Part) : Marks := { words := (loss p).words }

inductive Reach | named | file | all
deriving BEq

def mentionsLean (c : ConstantInfo) : Bool := c.type.getUsedConstants.any (·.getRoot == `Lean)

def reachAlone (p : Part) : Reach :=
  let shapes := p.added.any (· matches .inductInfo _)
  if p.isAmbient || (p.offers.any (· > 0) && (!shapes || p.added.any mentionsLean)) then .all
  else if p.scope.isSome then .file else .named

def reachOf (old new : Part) : Reach :=
  let offering := old.offers.any (· > 0) || new.offers.any (· > 0)
  let shapes := new.added.any (· matches .inductInfo _)
  let retyped := new.added.any fun c => match old.added.find? (·.name == c.name) with
    | none => Meta.isInstanceCore new.after.env c.name
    | some o => (o.type != c.type && (Meta.isInstanceCore new.after.env c.name || (!shapes && c matches .thmInfo _))) || (mentionsLean c && o.value? != c.value?)
  if old.offers != new.offers || old.traits != new.traits || old.isAmbient || new.isAmbient || (offering && (retyped || new.added.isEmpty || old.modifiers != new.modifiers)) then .all
  else if old.scope != new.scope then .file
  else .named

def opaqueOf (c : ConstantInfo) : ConstantInfo := match c with
  | .defnInfo d => if d.type.getForallBody.isSort then c else .axiomInfo { d with isUnsafe := false }
  | c => c

def labelFor (id : Nat) (old : Option Part) : String := (old.map (·.label)).getD s!"n{id}"

structure Patch where
  after : Option Nat
  tick : Nat
  removes : Bool := false
  delta : Delta

structure State where
  base : Environment
  plan : Plan
  foldersBesidesGame : List String := []
  files : Array Name := #[]
  sources : Std.HashMap Name Source := {}
  order : Array Name := #[]
  parts : Array (Option Part) := #[]
  line : Array Nat := #[]
  whole : Bool := false
  exact : Nat := 0
  tick : Nat := 0
  patches : Array Patch := #[]
  opaques : Kernel.Environment
  users : Std.HashMap Name (Std.HashSet Nat) := {}
  words : Std.HashMap String (Std.HashSet Nat) := {}
  written : NameMap String := {}
  unwritten : NameSet := {}
  model : Json := .null
  fingerprint : UInt64 × Bool := (0, false)

def State.part (st : State) (id : Nat) : Option Part := (st.parts[id]?).join
def State.at (st : State) (rank : Nat) : Option Part := st.line[rank]? >>= st.part
def State.put (st : State) (p : Part) : State :=
  { st with unwritten := st.unwritten.insert p.file, parts := if p.id < st.parts.size then st.parts.set! p.id (some p) else (st.parts ++ Array.replicate (p.id - st.parts.size) none).push (some p) }
def State.drop (st : State) (id : Nat) : State := match st.part id with
  | some p => { st with unwritten := st.unwritten.insert p.file, parts := st.parts.set! id none }
  | none => st
def State.modify (st : State) (id : Nat) (f : Part → Part) : State := { st with parts := st.parts.modify id (·.map f) }

def State.index (st : State) (old new : Option Part) (id : Nat) : State :=
  let toggle {α} [BEq α] [Hashable α] (m : Std.HashMap α (Std.HashSet Nat)) (was now : Array α) : Std.HashMap α (Std.HashSet Nat) :=
    let was := Std.HashSet.ofArray was; let now := Std.HashSet.ofArray now
    let m := was.fold (fun m k => if now.contains k then m else m.modify k (·.erase id)) m
    now.fold (fun m k => if was.contains k then m else m.alter k fun s => some ((s.getD {}).insert id)) m
  let names (p : Option Part) := (p.map (·.uses)).getD #[]
  let words (p : Option Part) := (p.map (·.words)).getD #[]
  let users := st.users; let texts := st.words
  let st := { st with users := {}, words := {} }
  { st with users := toggle users (names old) (names new), words := toggle texts (words old) (words new) }

def State.ranks (st : State) : Std.HashMap Nat Nat := Id.run do
  let mut out := {}
  for h : i in [0:st.line.size] do out := out.insert st.line[i] i
  return out

def State.envAfter (st : State) (ranks : Std.HashMap Nat Nat) (rank : Nat) : Environment := match st.at rank with
  | none => st.base
  | some p => graft p.after.env <| (st.patches.filter fun q => q.tick > p.tick && match q.after with | none => true | some id => (ranks[id]?).any (· ≤ rank)).map (·.delta)

def State.stateBefore (st : State) (ranks : Std.HashMap Nat Nat) (rank : Nat) (file : Name) : Command.State :=
  if rank == 0 then opening st.base file else
    let env := st.envAfter ranks (rank - 1)
    match st.at (rank - 1) with
    | some p => if p.file == file then { p.after with env } else opening env file
    | none => opening env file

def sortedByRank (ranks : Std.HashMap Nat Nat) (ps : Array Patch) : Array Patch :=
  let rank (p : Patch) := match p.after with | none => 0 | some id => ranks.getD id 0 + 1
  ps.qsort fun a b => rank a < rank b || (rank a == rank b && a.tick < b.tick)

partial def dependents (all : Array Source) (ns : Array Name) : Array Name :=
  let more := all.filterMap fun s => if !ns.contains s.name && s.imports.any ns.contains then some s.name else none
  if more.isEmpty then ns else dependents all (ns ++ more)

partial def order (all : Array Source) (todo : List Name) (done : Array Source) : Except String (Array Source) := do
  match todo with
  | [] => return done
  | _ =>
    let ready := todo.filter fun n => (all.find? (·.name == n)).any fun s => s.imports.all fun i => !(todo.contains i)
    if ready.isEmpty then throw s!"importが輪になっている: {todo}"
    let affected (n : Name) := (dependents all #[n]).size
    let leastAffectingFirst := (ready.map fun n => (affected n, n)).toArray.qsort (fun a b => a.1 < b.1 || (a.1 == b.1 && Name.lt a.2 b.2)) |>.map (·.2)
    order all (todo.filter (!ready.contains ·)) (done ++ leastAffectingFirst.filterMap fun n => all.find? (·.name == n))

def inOrderOfImports (all : Array Source) : Except String (Array Name) := do
  let imported := all.foldl (fun (s : NameSet) x => x.imports.foldl (·.insert ·) s) {}
  let (inner, outer) := all.partition fun s => imported.contains s.name
  return ((← order all (inner.map (·.name)).toList #[]) ++ outer).map (·.name)

def failure (notes : Array Json) : Json := Json.mkObj [("ok", false), ("notes", toJson notes)]
def stopped : Json := Json.mkObj [("stopped", true)]
def noteJson (file : String) (line column : Nat) (severity text : String) : Json :=
  Json.mkObj [("file", file), ("line", line), ("column", column), ("severity", severity), ("text", text)]
def note (file text : String) : Json := noteJson file 0 0 "error" text

structure Files where
  sources : Std.HashMap Name Source
  inputs : IO.Ref (Std.HashMap Name (Parser.InputContext × Parser.ModuleParserState))

def Files.source (fs : Files) (n : Name) : Source := fs.sources.getD n default
def Files.input (fs : Files) (n : Name) : IO (Parser.InputContext × Parser.ModuleParserState) := do
  if let some i := (← fs.inputs.get)[n]? then return i
  let ictx := Parser.mkInputContext (fs.source n).text (pathOf n).toString
  let (_, ps, _) ← Parser.parseHeader ictx
  fs.inputs.modify (·.insert n (ictx, ps))
  return (ictx, ps)

def notesOf (fs : Files) (ps : Array Part) : IO (Array Json) :=
  ps.flatMapM fun p => do
    if p.notes.isEmpty then return #[]
    let line := ((← fs.input p.file).1.fileMap.toPosition ⟨p.start⟩).line
    return p.notes.map fun n => noteJson (pathOf p.file).toString ((line : Int) + n.linesBelowStart).toNat n.column n.severity n.text

structure Work where
  marks : Marks := {}
  checked : Nat := 0
  verified : Nat := 0
  why : Array String := #[]
  touched : Array Nat := #[]
  gone : Array Name := #[]

inductive Outcome
  | done (st : State) (work : Work)
  | failed (st : State) (notes : Array Json) (doubtful : Bool)
  | stopped (st : State)
  | rest (st : State) (work : Work) (rank : Nat) (why : String)

def title (p : Part) : String :=
  let line := ((p.text.splitOn "\n").find? fun l => !l.trimAscii.toString.startsWith "/--" && !l.trimAscii.isEmpty).getD ""
  s!"{p.file}: {line.take 40}"

def heartbeats : Nat := 20000000

def State.passes (st : State) (id : Nat) : Bool := (st.part id).any fun p => if p.added.isEmpty then p.uses.isEmpty || p.scope.isSome else passesKernel (p.added.foldl withConstant st.opaques) heartbeats p.added

def State.settleBodies (st : State) (touched : Array Nat) (gone : Array Name) : State := Id.run do
  let now := touched.filterMap st.part
  let opaques := now.foldl (fun k p => p.added.foldl (fun k c => withConstant k (opaqueOf c)) k) (without st.opaques gone)
  let mut st := { st with opaques }
  for id in touched do
    let bodyFree := st.passes id
    st := st.modify id ({ · with bodyFree })
  return st

unsafe def checkInOrder (st : State) (fs : Files) (order : Array Name) (rank : Nat) (work : Work) (stop : IO Bool) : IO Outcome := do
  let intact := st
  let ranks := st.ranks
  let old := st.line.extract rank
  let mut waiting : Std.HashMap Name (List Nat) := {}
  for id in old.reverse do if let some p := st.part id then waiting := waiting.alter p.file fun l => some (id :: l.getD [])
  let mut st := st; let mut work := work
  let mut line := st.line.extract 0 rank
  let mut last := if rank == 0 then none else st.at (rank - 1)
  let mut env := if rank == 0 then st.base else st.envAfter ranks (rank - 1)
  let firstFile := (last.bind fun p => order.findIdx? (· == p.file)).getD 0
  let mut moved := false
  let mut fresh : Array Nat := #[]
  let mut used : Std.HashSet Nat := {}
  for f in order.extract firstFile do
    let (ictx, header) ← fs.input f
    let mut cs := opening env f
    let mut at_ := header
    if let some p := last then if p.file == f then cs := { p.after with env }; at_ := resumeAt p.stop
    let mut failed : Array Part := #[]
    repeat
      if ← stop then
        if moved || !work.marks.isEmpty then return .stopped intact
        return .stopped { st with line := line ++ old.filter (!used.contains ·), exact := line.size }
      let (stx, next, parsed) := parse ictx { cs with env := cs.env.setMainModule f } at_
      if Parser.isTerminalCommand stx && !parsed.hasErrors then break
      let start := at_.pos.byteIdx
      let text := String.Pos.Raw.extract ictx.inputString ⟨start⟩ next.pos
      let queue := (waiting[f]?).getD []
      let was := (queue.findIdx? fun id => (st.part id).any (·.text == text)).bind fun k => queue[k]?.map (·, k)
      let id := (was.map (·.1)).getD st.parts.size
      if let some (_, k) := was then
        if k > 0 then moved := true
        waiting := waiting.insert f (queue.drop (k + 1))
      else moved := true
      st := { st with tick := st.tick + 1 }
      let new ← elaborate st.plan f ictx stx parsed start next.pos.byteIdx cs id (labelFor id (st.part id)) st.tick
      work := { work with checked := work.checked + 1 }
      if new.failed then failed := failed.push new
      match was.bind fun (id, _) => st.part id with
      | some p =>
        let marks ← differ p new
        if marks.isEmpty && p.code == new.code then st := st.modify id fun _ => { new with bodyFree := p.bodyFree }
        else
          work := { work with marks := work.marks.union marks, gone := work.gone ++ p.names }
          st := (st.put new).index (some p) (some new) id; fresh := fresh.push id
      | none => st := (st.put new).index none (some new) id; fresh := fresh.push id
      line := line.push id; used := used.insert id
      cs := new.after; env := cs.env; at_ := next; last := some new
      if Parser.isTerminalCommand stx then break
    if !failed.isEmpty then
      let notes ← notesOf fs failed
      if intact.whole then return .failed intact notes (intact.exact < rank)
      let bad := failed.map (·.id)
      let good := line.extract 0 ((line.findIdx? bad.contains).getD 0)
      let mut kept := { st with line := good, exact := good.size, files := order }
      for id in line do unless good.contains id do kept := (kept.index (kept.part id) none id).drop id
      return .failed kept notes false
  let dropped := old.filter (!used.contains ·)
  let gone := work.gone ++ (dropped.filterMap st.part).flatMap (·.names)
  if !dropped.isEmpty then work := { work with marks := work.marks.union { typed := gone.foldl (·.insert ·) {} } }
  for id in dropped do st := (st.index (st.part id) none id).drop id
  let position (p : Patch) := match p.after with | none => true | some id => (ranks[id]?).any (· < rank)
  let whole := st.exact ≥ rank
  st := { st with line, files := order, whole := true, patches := if whole then #[] else st.patches.filter position, exact := if whole then line.size else st.exact }
  return .done st { work with touched := work.touched ++ fresh, gone }

structure CheckedFile where
  file : Name
  sees : NameSet
  parts : Array (Part × Delta)
  env : Environment

unsafe def checkFile (plan : Plan) (fs : Files) (file : Name) (index : Nat) (sees : NameSet) (env : Environment) : IO CheckedFile := do
  let (ictx, header) ← fs.input file
  let mut cs := opening env file
  let mut at_ := header
  let mut parts := #[]
  repeat
    let (stx, next, parsed) := parse ictx cs at_
    if Parser.isTerminalCommand stx && !parsed.hasErrors then break
    let new ← elaborate plan file ictx stx parsed at_.pos.byteIdx next.pos.byteIdx cs 0 s!"f{index}x{parts.size}" 0
    parts := parts.push (new, ← deltaOf plan cs.env new.after.env new.added)
    cs := new.after; at_ := next
    if Parser.isTerminalCommand stx then break
  return { file, sees := sees.insert file, parts, env := cs.env }

unsafe def checkTogether (st : State) (fs : Files) (order : Array Name) : IO (Option Outcome) := do
  for f in order do discard <| fs.input f
  let finished ← IO.mkRef (#[] : Array CheckedFile)
  let mut tasks : NameMap (Task (Except IO.Error Unit)) := {}
  for h : index in [0:order.size] do
    let file := order[index]
    let imports := (fs.source file).imports.filter order.contains
    let work (results : List (Except IO.Error Unit)) : IO Unit := do
      for r in results do ofExcept r
      let done ← finished.get
      let known := order.filterMap fun f => done.find? (·.file == f)
      let direct := known.filter fun c => imports.contains c.file
      let sees : NameSet := direct.foldl (fun s c => c.sees.foldl (·.insert ·) s) {}
      let nearest := direct.foldl (init := none) fun best c => if best.all fun (b : CheckedFile) => b.sees.size < c.sees.size then some c else best
      let already := (nearest.map (·.sees)).getD {}
      let others := order.filter fun f => sees.contains f && !already.contains f
      let deltas := others.flatMap fun f => ((known.find? (·.file == f)).map (·.parts.map (·.2))).getD #[]
      let checked ← checkFile st.plan fs file index sees (graft ((nearest.map (·.env)).getD st.base) deltas)
      finished.modify (·.push checked)
    tasks := tasks.insert file (← IO.mapTasks work (imports.toList.filterMap tasks.find?))
  for (_, t) in tasks do ofExcept t.get
  let files ← finished.get
  if !joinable (files.flatMap (·.parts.map (·.1))) then return none
  let mut st := { st with parts := #[], line := #[], users := {}, words := {}, patches := #[], opaques := kernelOf st.base, files := order, exact := 0 }
  let mut env := st.base
  let mut failed := #[]
  let mut checked := 0
  for f in order do
    for (p, delta) in ((files.find? (·.file == f)).map (·.parts)).getD #[] do
      checked := checked + 1
      if p.failed then failed := failed.push p
      unless failed.isEmpty do continue
      env := graft env #[delta]
      let id := st.parts.size
      let p := { p with id, tick := st.tick + 1, after := { p.after with env } }
      st := { (st.put p).index none (some p) id with tick := st.tick + 1, line := st.line.push id }
  if !failed.isEmpty then return some (.failed st (← notesOf fs failed) true)
  return some (.done { st with whole := true } { checked, touched := st.line })
where
  joinable (parts : Array Part) : Bool := Id.run do
    let mut declared : NameSet := {}
    for p in parts do
      if p.isAmbient || p.names.any declared.contains then return false
      declared := p.names.foldl (·.insert ·) declared
    return true

inductive Slot
  | keep (id : Nat) (start : Nat)
  | write (old : Option Nat) (start : Nat) (text : String)

structure Plans where
  slots : Array (Slot × Name) := #[]
  removed : Array (Nat × Option Nat) := #[]

def headline (text : String) : List String :=
  (((text.splitOn "\n").find? fun l => !l.startsWith "/--" && !l.startsWith "@[" && !l.trimAscii.isEmpty).getD "").splitOn " " |>.take 2

def pairs (st : State) (olds : Array Nat) (news : Array (Nat × String)) : Array (Option Nat) := Id.run do
  if olds.size == news.size then return olds.map some
  let mut left := olds.toList
  let mut out := #[]
  for (_, text) in news do
    match left.find? fun id => (st.part id).any fun p => headline p.text == headline text with
    | some id => left := left.dropWhile (· != id) |>.drop 1; out := out.push (some id)
    | none => out := out.push none
  return out

def startsAt (text : String) (pos : Nat) (piece : String) : Bool :=
  pos + piece.utf8ByteSize ≤ text.utf8ByteSize && String.Pos.Raw.extract text ⟨pos⟩ ⟨pos + piece.utf8ByteSize⟩ == piece

def align (st : State) (fs : Files) (ranks : Std.HashMap Nat Nat) : IO (Except Nat Plans) := do
  let mut plans : Plans := {}
  let mut mine : Std.HashMap Name (Array Nat) := {}
  for id in st.line do if let some p := st.part id then mine := mine.alter p.file fun a => some ((a.getD #[]).push id)
  let mut before : Option Nat := none
  for f in st.files do
    let olds := (mine[f]?).getD #[]
    let source := (fs.source f).text
    let kept := olds.filterMap st.part
    if kept.all (fun p => startsAt source p.start p.text) && (kept.back?.map Part.stop) == some source.utf8ByteSize then
      plans := { plans with slots := plans.slots ++ kept.map fun p => (Slot.keep p.id p.start, f) }
      before := olds.back?; continue
    let (ictx, header) ← fs.input f
    let mut pos := header.pos.byteIdx
    let mut i := 0
    let mut pending : Array (Nat × String) := #[]
    repeat
      let here := olds[i]? >>= st.part
      let next := olds[i + 1]? >>= st.part
      if pending.isEmpty then if let some p := here then
        if startsAt source pos p.text && (match next with | some q => startsAt source (pos + p.text.utf8ByteSize) q.text | none => pos + p.text.utf8ByteSize == source.utf8ByteSize) then
          plans := { plans with slots := plans.slots.push (.keep p.id pos, f) }
          before := some p.id; pos := pos + p.text.utf8ByteSize; i := i + 1; continue
      let firstRank := match before with | none => 0 | some id => ranks.getD id 0 + 1
      let state := st.stateBefore ranks firstRank f
      let (stx, stop, log) := parse ictx { state with env := state.env.setMainModule f } (resumeAt pos)
      if log.hasErrors then return .error firstRank
      let ended := Parser.isTerminalCommand stx
      let text := String.Pos.Raw.extract source ⟨pos⟩ stop.pos
      let met := if ended then some olds.size else (List.range' i (olds.size - i)).find? fun j => (olds[j]? >>= st.part).any (·.text == text)
      match met with
      | none => pending := pending.push (pos, text)
      | some j =>
        let was := olds.extract i j
        let paired := pairs st was pending
        for h : k in [0:pending.size] do plans := { plans with slots := plans.slots.push (.write (paired[k]?.join) pending[k].1 pending[k].2, f) }
        for id in was do unless paired.contains (some id) do plans := { plans with removed := plans.removed.push (id, before) }
        pending := #[]
        if let some id := olds[j]? then
          plans := { plans with slots := plans.slots.push (.keep id pos, f) }
          before := some id
        i := j + 1
      if ended then break
      pos := stop.pos.byteIdx
  return .ok plans

unsafe def checkByPart (st : State) (fs : Files) (plans : Plans) : IO Outcome := do
  let intact := st
  let formerRanks := st.ranks
  let mut st := st; let mut work : Work := {}
  let mut line : Array Nat := #[]
  let mut must : Std.HashMap Nat String := {}
  let mut texts : Std.HashMap Nat (Name × Nat × String) := {}
  for (slot, file) in plans.slots do
    match slot with
    | .keep id start => line := line.push id; if (st.part id).any (·.start != start) then st := st.modify id ({ · with start })
    | .write old start text =>
      let id := old.getD (st.parts.size)
      if old.isNone then st := { st with parts := st.parts.push none }
      line := line.push id; must := must.insert id "直した"; texts := texts.insert id (file, start, text)
  st := { st with line }
  let ranks := st.ranks
  let mut marks : Marks := {}
  let mut broad : Option (Nat × String) := none
  let mut shaken : Std.HashSet Nat := {}
  let mut firstTouched := line.size
  for (id, _) in plans.removed do
    let some p := st.part id | continue
    let mut before : Option Nat := none
    for q in (intact.line.extract 0 (formerRanks.getD id 0)).reverse do if ranks.contains q then before := some q; break
    let rank := match before with | none => 0 | some q => ranks.getD q 0 + 1
    firstTouched := min firstTouched rank
    st := { st with tick := st.tick + 1 }
    st := { st with patches := (st.patches.filter (·.after != some id)).push { after := before, tick := st.tick, removes := true, delta := { gone := p.names, goneAliases := p.aliases } } }
    let orphans := intact.patches.filter fun q => q.after == some id && (q.removes || !q.delta.gone.isEmpty)
    for q in orphans do st := { st with patches := st.patches.push { after := before, tick := st.tick, removes := true, delta := { gone := q.delta.gone, goneAliases := q.delta.goneAliases } } }
    marks := marks.union (loss p)
    work := { work with gone := work.gone ++ p.names, why := work.why.push s!"{title p} ← 消した" }
    match reachAlone p with
    | .all => if broad.all (·.1 > rank) then broad := some (rank, title p)
    | .file => for h : r in [rank:line.size] do if (texts[line[r]]?.map (·.1) <|> (st.part line[r]).map (·.file)) == some p.file then shaken := shaken.insert line[r]
    | .named => pure ()
    st := (st.index (some p) none id).drop id
  let mut todo : Std.TreeSet Nat compare := {}
  let after (st : State) (m : Marks) (rank : Nat) (todo : Std.TreeSet Nat compare) : Std.TreeSet Nat compare := Id.run do
    let mut todo := todo
    let add (todo : Std.TreeSet Nat compare) (ids : Option (Std.HashSet Nat)) := match ids with
      | none => todo
      | some ids => ids.fold (fun t u => match ranks[u]? with | some r => if r ≥ rank then t.insert r else t | none => t) todo
    for n in m.typed do todo := add todo st.users[n]?
    for n in m.code do todo := add todo st.users[n]?
    for w in m.words do todo := add todo st.words[w]?
    return todo
  for (id, _) in must do todo := todo.insert (ranks.getD id 0)
  for id in shaken do todo := todo.insert (ranks.getD id 0)
  if let some (r, _) := broad then if r < line.size then todo := todo.insert r
  todo := after st marks 0 todo
  let mut failed : Array Part := #[]
  repeat
    while !todo.isEmpty do
      let rank := todo.min!
      todo := todo.erase rank
      if broad.any (·.1 ≤ rank) then
        todo := todo.insert rank
        break
      let id := line[rank]!
      let old := st.part id
      let (file, start, text) := (texts[id]?).getD ((old.map fun p => (p.file, p.start, p.text)).getD (.anonymous, 0, ""))
      if let some p := failed[0]? then if p.file != file then break
      let some reason := must[id]? <|> (if shaken.contains id then some "ファイルの文脈" else none) <|> old.bind fun p =>
          (p.uses.find? marks.typed.contains |>.map fun n => s!"型 {n}") <|> (p.uses.find? marks.code.contains |>.map fun n => s!"展開 {n}")
          <|> (p.words.find? marks.words.contains |>.map fun w => s!"名前 {w}") | continue
      let before := st.stateBefore ranks rank file
      let (ictx, _) ← fs.input file
      let (stx, stop, parsed) := parse ictx { before with env := before.env.setMainModule file } (resumeAt start)
      if stop.pos.byteIdx != start + text.utf8ByteSize then
        if !failed.isEmpty then break
        return .rest { st with exact := min st.exact firstTouched } { work with marks } rank "区切りが変わった"
      st := { st with tick := st.tick + 1 }
      let new ← elaborate st.plan file ictx stx parsed start stop.pos.byteIdx before id (labelFor id old) st.tick
      firstTouched := min firstTouched rank
      work := { work with checked := work.checked + 1, why := work.why.push s!"{title new} ← {reason}" }
      if new.failed then failed := failed.push new
      let (found, reach) ← match old with
        | some p => do
          let m ← differ p new
          pure (if must.contains id || shaken.contains id then m.union { typed := if p.modifiers != new.modifiers then new.names.foldl (·.insert ·) {} else {} } else m, reachOf p new)
        | none => pure (gain new, reachAlone new)
      marks := marks.union found
      let was := (old.map (·.names)).getD #[]
      let earlier := (st.patches.filter fun q => q.after == some id && !q.removes)
      let gone := (earlier.flatMap (·.delta.gone) ++ was).filter (!new.names.contains ·)
      let goneAliases := (earlier.flatMap (·.delta.goneAliases) ++ (old.map (·.aliases)).getD #[]).filter (!new.aliases.contains ·)
      let delta := { (← deltaOf st.plan before.env new.after.env new.added) with gone, goneAliases }
      let patches := (st.patches.filter fun q => q.removes || q.after != some id).push { after := some id, tick := st.tick, delta }
      st := { (st.put new).index old (some new) id with patches := sortedByRank ranks patches }
      unless work.touched.contains id do work := { work with touched := work.touched.push id }
      work := { work with gone := work.gone ++ was }
      match reach with
      | .all => broad := some (rank + 1, title new)
      | .file => for r in [rank + 1:line.size] do if (texts[line[r]!]?.map (·.1) <|> (st.part line[r]!).map (·.file)) == some file then shaken := shaken.insert line[r]!; todo := todo.insert r
      | .named => pure ()
      if broad.isSome && rank + 1 < line.size then todo := todo.insert (rank + 1)
      todo := after st found (rank + 1) todo
    if !failed.isEmpty then return .failed intact (← notesOf fs failed) (work.checked > 1 || !intact.patches.isEmpty || !plans.removed.isEmpty)
    let mut verify : Std.TreeSet Nat compare := {}
    let mut bodies : NameSet := {}
    let mut front := marks.body.toArray
    let freshest := work.touched.filterMap fun id => do return (← ranks[id]?, (← st.part id).tick)
    let mut met : Std.HashSet Nat := work.touched.foldl (init := {}) fun met id =>
      let overtaken := match ranks[id]?, st.part id with
        | some rank, some p => freshest.any fun (r, tick) => r < rank && tick > p.tick
        | _, _ => false
      if overtaken then met else met.insert id
    unless marks.body.isEmpty do
      for h : rank in [firstTouched:line.size] do
        if let some p := st.part line[rank] then
          if p.added.isEmpty && !p.bodyFree && !met.contains p.id then verify := verify.insert rank
    while !front.isEmpty do
      let n := front.back!
      front := front.pop
      for u in (st.users[n]?).getD {} do
        if met.contains u then continue
        met := met.insert u
        let some p := st.part u | continue
        unless p.bodyFree do verify := verify.insert (ranks.getD u 0)
        for c in p.names do unless bodies.contains c do bodies := bodies.insert c; front := front.push c
    for rank in verify do
      if broad.any (·.1 ≤ rank) then break
      let some p := st.at rank | continue
      work := { work with verified := work.verified + 1 }
      unless !p.added.isEmpty && passesKernel (kernelOf (st.envAfter ranks rank)) heartbeats p.added do
        must := must.insert p.id "核の検査に通らない"; todo := todo.insert rank
    if let some (r, why) := broad then
      if r < line.size && todo.all (r ≤ ·) then
        return .rest { st with exact := min st.exact firstTouched } { work with marks, why := work.why.push s!"{why} ← 広く効く" } r why
    if todo.isEmpty then break
  return .done { st with exact := min st.exact firstTouched } { work with marks }

partial def typesHeldBy (env : Environment) (todo : List Name) (seen : NameSet := {}) : NameSet := match todo with
  | [] => seen
  | n :: todo =>
    if seen.contains n || !isGame env n then typesHeldBy env todo seen else
      let held := match env.find? n with
        | some (.inductInfo i) => parentsOf env n ++ i.ctors.toArray.flatMap fun c => ((env.find? c).map fun (ci : ConstantInfo) => ci.type.getUsedConstants).getD #[]
        | some (.defnInfo d) => if d.type.isSort then d.value.getUsedConstants else #[]
        | _ => #[]
      typesHeldBy env (held.toList ++ todo) (seen.insert n)

partial def importedFrom (sources : Std.HashMap Name Source) (todo : List Name) (seen : NameSet := {}) : NameSet := match todo with
  | [] => seen
  | n :: todo => match sources[n]? with
    | some s => if seen.contains n then importedFrom sources todo seen else importedFrom sources (s.imports.toList ++ todo) (seen.insert n)
    | none => importedFrom sources todo seen

def modelMistakes (st : State) (env : Environment) (parts : Array Part) : Array Part := Id.run do
  let types := typesHeldBy env [`Game.World]
  let files := importedFrom st.sources ((parts.filter (·.names.contains `Game.World)).map (·.file)).toList
  let mut stages : Array Name := #[]
  let mut openers : NameMap Nat := {}
  for p in parts do for s in p.goals do
    unless stages.contains s do stages := stages.push s; openers := openers.insert s p.id
  let flows := Igata.Model.flows env
  let systems := Igata.Model.systems env
  let assemblers := parts.filter fun p => systems.any fun x => p.names.contains x.goal
  let reached := assemblers.map fun p => (p, importedFrom st.sources [p.file])
  let written (n : Name) := !n.isInternalDetail && (declRangeExt.find? env n).isSome
  let declaredIn : Std.HashMap Name Name := parts.foldl (fun m p => (p.names.filter written).foldl (·.insert · p.file) m) {}
  let seenFrom : NameMap NameSet := parts.foldl (fun m p => if m.contains p.file then m else m.insert p.file (importedFrom st.sources [p.file])) {}
  let idle := stages.filter fun s => !flows.any (·.stages.contains s)
  return parts.filterMap fun p =>
    let isFlow := flows.any fun f => p.names.contains f.name
    let astray := if isFlow then #[] else (p.uses.filter fun u => stages.contains u && !p.names.contains u).map fun u =>
      { linesBelowStart := 0, column := 0, severity := "error", text := s!"段 `{u}` をじかに呼んでいます。`flow` に並べます。" : Note }
    let unused := (idle.filter fun s => openers.find? s == some p.id).map fun s =>
      { linesBelowStart := 0, column := 0, severity := "error", text := s!"段 `{s}` が、どの `flow` にも並んでいません。" : Note }
    let unassembled := (systems.filter fun x => p.names.contains x.name && reached.any fun (q, files) => q.names.contains x.goal && !(q.uses.contains x.name && files.contains p.file)).map fun x =>
      { linesBelowStart := 0, column := 0, severity := "error", text := s!"規則 `{x.name}` が、`assemble` に届いていません。`assemble` のあるファイルから読み込みます。" : Note }
    let nameless := (p.nameless.filter fun n => n.requiredWith.all types.contains).map fun n =>
      { linesBelowStart := n.linesBelowStart, column := n.column, severity := "error", text := s!"{n.name} に、図に出す表示名 `/-- … -/` がありません。" : Note }
    let looking := if !files.contains p.file then none else p.uses.find? fun u => (moduleOf? env u).any modulesOfLookAndSound.contains
    let dependent := looking.toArray.map fun u =>
      { linesBelowStart := 0, column := 0, severity := "error", text := s!"モデルが、見た目か音の `{u}` に頼っています。`Game.World` から読み込まないファイルに書きます。" : Note }
    let sees := (seenFrom.find? p.file).getD {}
    let unimported := ((if p.added.isEmpty then #[] else p.uses).findSome? fun u => (declaredIn[u]?).bind fun f => if sees.contains f then none else some (u, f)).toArray.map fun (u, f) =>
      { linesBelowStart := 0, column := 0, severity := "error", text := s!"`{u}` のある `{f}` を読み込んでいません。`import {f}` を足します。" : Note }
    let unlisted := if !p.roles.isEmpty || !p.uses.contains `Igata.Color.ofRole then #[] else
      #[{ linesBelowStart := 0, column := 0, severity := "error", text := "色をじかに作っています。`palette` の色を使います。" : Note }]
    let unnamed := if !p.drawn.isEmpty || !p.uses.any (fun u => u == `Igata.Picture.ofPlace || u == `Igata.PictureOrShapes.ofPlace) then #[] else
      #[{ linesBelowStart := 0, column := 0, severity := "error", text := "画像を番号で選んでいます。`pictures` の名前を使います。" : Note }]
    let all := unimported ++ unlisted ++ unnamed ++ nameless ++ dependent ++ astray ++ unused ++ unassembled
    if all.isEmpty then none else some { p with notes := all }

unsafe def finish (st : State) (fs : Files) (out : System.FilePath) (work : Work) (t0 : Nat) : IO (State × Json) := do
  let mut st := st.settleBodies work.touched work.gone
  let size := st.line.size
  let env := if size == 0 then st.base else st.envAfter st.ranks (size - 1)
  if !work.marks.isEmpty || st.model.isNull then st := { st with fingerprint := fingerprint env `Game.World }
  let parts := st.line.filterMap st.part
  let failed := parts.filter Part.failed
  if !failed.isEmpty then return (st, failure (← notesOf fs failed))
  let missing := [`Game.World, `Game.Tuning, `Game.Action].filter fun n => (env.find? n).isNone
  let broken ← if missing.isEmpty then checkContract (contract ++ if st.foldersBesidesGame.contains "Test" then testContract else []) env else pure #[s!"{missing} が見つからない"]
  if !broken.isEmpty then return (st, failure (broken.map (note "" ·)))
  let mistaken := modelMistakes st env parts
  if !mistaken.isEmpty then return (st, failure (← notesOf fs mistaken))
  let settled := st.exact == size
  if settled || st.model.isNull then st := { st with model := ← modelJson env }
  else st := { st with model := ((st.model.setObjVal! "knobs" (knobsJson (parts.flatMap (·.knobs)))).setObjVal! "palette" (paletteJson (parts.flatMap (·.roles)) (parts.flatMap (·.painted)))).setObjVal! "pictures" (picturesJson (parts.flatMap (·.drawn))) }
  let mut changed := #[]
  for f in st.files do
    if st.written.contains f && !st.unwritten.contains f then continue
    let code := moduleCode f (parts.filter fun p => p.file == f && !p.code.isEmpty)
    if st.written.find? f != some code then
      IO.FS.writeFile (out / s!"{f}.c") code
      changed := changed.push f.toString
      st := { st with written := st.written.insert f code }
  st := { st with unwritten := {} }
  return (st, Json.mkObj [("ok", true), ("notes", toJson (← notesOf fs parts)), ("changed", toJson changed),
    ("hears", toJson ((parts.find? fun p => p.names.contains `Game.heard).map (·.file.toString))),
    ("order", toJson (st.files.map (·.toString))), ("fingerprint", if st.fingerprint.2 then toJson (toString st.fingerprint.1) else Json.null),
    ("model", st.model), ("settled", settled), ("why", toJson work.why), ("parts", size), ("checked", work.checked), ("verified", work.verified), ("ms", (← IO.monoMsNow) - t0)])
where
  moduleCode (f : Name) (parts : Array Part) : String :=
    let code := parts.map fun p => s!"\n#define _G_initialized _G_{p.label}\n{p.code}\n#undef _G_initialized\n"
    let start := parts.map fun p => s!"  lean_dec(initialize_Part_{p.label}(1));\n"
    let own := "initialize_" ++ (f.toString.replace "_" "__").replace "." "_"
    String.join code.toList ++ s!"\nLEAN_EXPORT lean_object *{own}(uint8_t builtin) \{\n{String.join start.toList}  return lean_io_result_mk_ok(lean_box(0));\n}\n"

unsafe def build (st : State) (out : System.FilePath) (whole draft : Bool) (stop : IO Bool) : IO (State × Json) := do
  let t0 ← IO.monoMsNow
  let names ← ("Game" :: st.foldersBesidesGame).toArray.flatMapM fun (dir : String) => do
    return (← System.FilePath.readDir ⟨dir⟩).filterMap fun f => if f.fileName.endsWith ".lean" then some (.str (.mkSimple dir) (f.fileName.dropEnd 5).toString) else none
  let sources ← (names.qsort Name.lt).mapM (readSource st.sources)
  let mistakes := sources.flatMap fun s => s.mistakes.map fun (at_, text) => noteJson (pathOf s.name).toString at_.line at_.column "error" text
  if !mistakes.isEmpty then return (st, failure mistakes)
  let sameImports := sources.size == st.sources.size && sources.all fun s => (st.sources[s.name]?).any (·.imports == s.imports)
  let order ← if sameImports then pure st.order else match inOrderOfImports sources with
    | .error e => return (st, failure #[note "Game" e])
    | .ok order => pure order
  let st := { st with order, sources := sources.foldl (fun m s => m.insert s.name s) {} }
  let fs : Files := { sources := st.sources, inputs := ← IO.mkRef {} }
  let intact := st
  let inOrder (st : State) (rank : Nat) (work : Work) := checkInOrder st fs order rank work stop
  let together ← if draft && !st.whole then checkTogether st fs order else pure none
  let outcome ←
    if let some outcome := together then pure outcome
    else if whole || st.files != order then
      let agreed := agreement st fs order
      let rank := if whole then min agreed st.exact else agreed
      if st.whole && st.files == order && rank == st.line.size then pure (.done st {}) else inOrder st rank {}
    else match ← align st fs st.ranks with
      | .error rank => inOrder st (min rank (agreement st fs order)) { why := #["構文を読むには前の宣言が要る"] }
      | .ok plans => checkByPart st fs plans
  let outcome ← match outcome with
    | .rest st work rank why => inOrder st rank { work with why := work.why.push why }
    | o => pure o
  match outcome with
  | .done st work => finish st fs out work t0
  | .failed st notes doubtful => return (if intact.whole then intact else st, (failure notes).setObjVal! "doubtful" doubtful)
  | .stopped st => return (st, stopped)
  | .rest .. => return (intact, failure #[note "" "検査を続けられない"])
where
  agreement (st : State) (fs : Files) (order : Array Name) : Nat := Id.run do
    let mut file := 0; let mut rank := 0; let mut pos := 0
    for id in st.line do
      let some p := st.part id | break
      let k := (order.findIdx? (· == p.file)).getD order.size
      let ended (j : Nat) := (order[j]?).any fun f => st.files[j]? == some f
      if k < file || !ended k then break
      if k > file then
        if (order.extract 0 k) != st.files.extract 0 k || pos != (fs.source order[file]!).text.utf8ByteSize && rank > 0 then return rank - 1
        file := k
      let text := (fs.source p.file).text
      if !startsAt text p.start p.text then return rank - 1
      rank := rank + 1; pos := p.stop
    return if rank == st.line.size && pos != (fs.source order[file]!).text.utf8ByteSize then rank - 1 else rank

end Serve

unsafe def main (foldersBesidesGame : List String) : IO Unit := do
  let some home := (← IO.appPath).parent >>= (·.parent) | throw (.userError "Leanの場所が分からない")
  initSearchPath home
  enableInitializersExecution
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  let base ← importModules (loadExts := true) #[{ module := `Init }, { module := `Igata }] {} (trustLevel := 0)
  let mut st : Serve.State := { base, plan := ← mkPlan, opaques := kernelOf base, foldersBesidesGame }
  stdout.putStrLn "{\"ready\":true}"; stdout.flush
  let waiting ← IO.mkRef (#[] : Array String)
  let closed ← IO.mkRef false
  let readWhileWorking : IO Unit := do
    repeat
      let line := (← stdin.getLine).trimAscii.toString
      if line.isEmpty then closed.set true; break
      waiting.modify (·.push line)
  let _ ← IO.asTask (prio := .dedicated) readWhileWorking
  repeat
    let lines ← waiting.modifyGet fun w => (w.extract 0 1, w.extract 1 w.size)
    let some line := lines[0]? | do
      if ← closed.get then break
      IO.sleep 1; continue
    let words := (line.splitOn " ").toArray
    let afresh := words[0]! == "afresh"
    let whole := afresh || words[0]! == "settle"
    let stop : IO Bool := if whole then return !(← waiting.get).isEmpty else return false
    let reply ← try
        let (s, j) ← Serve.build (if afresh then { st with exact := 0 } else st) (line.drop (words[0]!.length + 1)).toString whole (words[0]! == "draft") stop
        st := s; pure j
      catch e => pure (Serve.failure #[Serve.note "" (toString e)])
    stdout.putStrLn reply.compress; stdout.flush
