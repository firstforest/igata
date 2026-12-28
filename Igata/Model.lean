import Lean.Elab.Command
import Igata.Crowd
import Igata.Trait
namespace Igata.Model
open Lean Elab Command Parser Parser.Command
open Lean.Parser.Term (bracketedBinder matchAlt)

inductive Origin
  | nowhere
  | state (name : Name)
  | anyState
deriving Inhabited, Repr, BEq

private def lower (n : Name) : Name :=
  .mkSimple (n.getString!.decapitalize)

def arrival (transition : Name) (target : Option Name) : Name := transition ++ `Next ++ (target.map lower).getD `gone

structure Transition where
  name : Name
  source : Origin
  targets : Array (Option Name)
deriving Inhabited, Repr

def Transition.arrivals (t : Transition) : Array (Option Name × Name) :=
  if t.targets.size = 1 then t.targets.map (·, t.name) else t.targets.map fun target => (target, arrival t.name target)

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

syntax lostClause := ", " &"lost" " => " ident (ppSpace Lean.Parser.Term.structInst)?
syntax stateField := modelField (lostClause)?
declare_syntax_cat machineItem (behavior := both)
syntax (docComment)? &"state " ident (hasTraits)? (&" where" manyIndent(ppLine stateField))? : machineItem
syntax transitionKind := &"transition " <|> &"entry "
syntax destination := (docComment ppSpace)? ident
syntax dropsClause := ppSpace &"drops " ident,+
syntax (docComment)? transitionKind ident (ppSpace bracketedBinder)* " : " sepBy1(destination, " | ") (dropsClause)? Lean.Parser.Command.declValSimple : machineItem
syntax (docComment)? "machine " ident (ppSpace bracketedBinder)* &" where" manyIndent(ppLine machineItem) : command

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
  | always (forgets : Bool) (go : Term)
  | whileThere (go : Term)

private partial def following (remaps : Array (Expr × Ident)) (type : Expr) : MetaM Following := do
  let type ← Meta.whnfR type
  let remapOf (e : Expr) : Option Ident := (remaps.find? (·.1 == e)).map (·.2)
  if !remaps.any fun (roster, _) => type.containsFVar roster.fvarId! then return .unchanged
  let inside (t : Expr) (always whileThere : Term → MetaM Term) : MetaM Following := do
    match ← following remaps t with
    | .unchanged => return .unchanged
    | .always forgets go => return .always forgets (← always go)
    | .whileThere go => return .always true (← whileThere go)
  match type.getAppFnArgs with
  | (``Ref, #[roster]) => if let some m := remapOf roster then return .whileThere (← `(Crowd.Remap.current $m))
  | (``Option, #[t]) => return ← inside t (fun go => `(Option.map $go)) (fun go => `(fun x => Option.bind x $go))
  | (``Array, #[t]) => return ← inside t (fun go => `(Array.map $go)) (fun go => `(Array.filterMap $go))
  | (head, args) =>
    if let some info := (← getEnv).find? (head ++ `follow) then
      let go ← `($(mkIdent (`_root_ ++ head ++ `follow)) $((args.filterMap remapOf).map fun x => (⟨x.raw⟩ : Term))*)
      return if info.type.getForallBody.isAppOf ``Option then .whileThere go else .always false go
  throwError "`{type}` を、入れ替わった後の名簿へ移せない。`follow` を書く"

private structure Loss where
  state : Name
  field : Ident
  goal : Ident
  body : Term

private def Loss.lost (l : Loss) : Name := l.field.getId.appendAfter "Lost"

private structure Roster where
  owner : Ident
  names : Array Ident
  canVanish : Bool

namespace Roster
def before (r : Roster) : Array Ident := r.names.map (suffixed "Before")
def remaps (r : Roster) : Array Ident := r.names.map (suffixed "Remap")
def kept (r : Roster) (t : Term) : CommandElabM Term := if r.canVanish then `(some $t) else return t

def define (r : Roster) (name : Name) (from_ : Name) (body : Term) : CommandElabM Unit := do
  let now : Term ← `($r.owner $r.names*)
  let result ← if r.canVanish then `(Option $now) else pure now
  let remaps ← ((r.before.zip r.names).zip r.remaps).mapM fun ((old, new), remap) => `(bracketedBinder| ($remap : @& Crowd.Remap $old $new))
  elabCommand (← `(command| def $(mkIdent name):ident $(← hidden (r.before ++ r.names)):bracketedBinder* $remaps:bracketedBinder* ($(mkIdent `s) : $(mkIdent from_) $r.before*) : $result := $body))
end Roster

private partial def namesRead (s : Syntax) : Array Syntax :=
  if s.isIdent then #[s]
  else if s.isOfKind ``Term.structInstField && !s[1].isNone then namesRead s[1]
  else s.getArgs.flatMap namesRead

private def Loss.define (r : Roster) (l : Loss) : CommandElabM Unit := do
  let full := (← getCurrNamespace) ++ r.owner.getId
  let own := r.owner.getId ++ l.state
  let reads := namesRead l.body
  let others := (getStructureFields (← getEnv) (full ++ l.state)).filter fun f => f != l.field.getId && reads.any (·.getId.getRoot == f)
  if let some lost := reads.find? (·.getId.getRoot == l.field.getId) then
    throwErrorAt lost "`{l.field.getId}` の相手は消えたので、行き先では使えない"
  let short := own ++ l.lost
  let body ← others.foldrM (init := l.body) fun f body => `(let $(mkIdent f):ident := $(mkIdent (`s ++ f)); $body)
  withRef l.goal do elabCommand (← `(command| def $(mkIdent short):ident $(← hidden r.names):bracketedBinder* ($(mkIdent `s) : $(mkIdent own) $r.names*) : $(mkIdentFrom l.goal (r.owner.getId ++ l.goal.getId)) $r.names* := $body))

private def followState (r : Roster) (losses : Array Loss) (state : Ident) (typed : Array Ident) : CommandElabM Unit := do
  let env ← getEnv
  let name := (← getCurrNamespace) ++ r.owner.getId ++ state.getId
  let fields := getStructureFields env name
  let ways ← liftTermElabM <| Meta.forallTelescope (getStructureCtor env name).type fun xs _ => do
    let remaps := (xs.extract 0 r.names.size).zip r.remaps
    (xs.extract r.names.size xs.size).mapM fun x => do following remaps (← Meta.inferType x)
  let s := mkIdent `s
  let mut now : Array Term := #[]; let mut pointing : Array (Ident × Term × Term) := #[]
  for f in fields, way in ways do
    let old : Term := ⟨mkIdent (`s ++ f)⟩
    let loss := losses.find? fun l => l.state == state.getId && l.field.getId == f
    let place : Syntax := ((typed.find? (·.getId == f)).map (·.raw)).getD state
    match way, loss with
    | .unchanged, none => now := now.push old
    | .always false go, none => now := now.push (← `($go $old))
    | .unchanged, some l | .always false _, some l => throwErrorAt l.goal "`{f}` に、消える相手はいない。`lost` は要らない"
    | .always true go, some l =>
      unless l.goal.getId == `forget do throwErrorAt l.goal "`{f}` は、相手が消えても空けられる。`lost => forget` と書く"
      now := now.push (← `($go $old))
    | .always true _, none => throwErrorAt place "`{f}` の相手が消えた時を書いていない。`, lost => forget` を付ける"
    | .whileThere _, none => throwErrorAt place "`{f}` の相手が消えた時を書いていない。`, lost => 行き先の状態` か `, lost => gone` を付ける"
    | .whileThere go, some l =>
      if l.goal.getId == `forget then throwErrorAt l.goal "`{f}` は空にできないので、忘れられない。`Option` で包むか、行き先の状態を書く"
      let away ← if l.goal.getId == `gone then `(none) else
        `($(mkIdent (r.owner.getId ++ l.goal.getId ++ `follow)) $r.remaps* ($(mkIdent (r.owner.getId ++ state.getId ++ l.lost)) $s))
      now := now.push (mkIdent f); pointing := pointing.push (mkIdent f, ← `($go $old), away)
  let names := fields.map Lean.mkIdent
  let going ← r.kept (← `(.$(mkIdent (lower state.getId)):ident { $[$names:ident := $now],* }))
  let body ← pointing.foldrM (init := going) fun (f, asked, away) going => `(match $asked:term with | some $f:ident => $going | none => $away)
  r.define (r.owner.getId ++ state.getId ++ `follow) (r.owner.getId ++ state.getId) body

private def defineFollow (r : Roster) (states : Array (Ident × Array Ident)) (losses : Array Loss) : CommandElabM (Array Transition) := do
  let moving := losses.filter fun l => l.goal.getId != `gone && l.goal.getId != `forget
  let mut waiting := states
  while !waiting.isEmpty do
    let blocked (s : Ident) := moving.find? fun l => l.state == s.getId && waiting.any (·.1.getId == l.goal.getId)
    let (later, ready) := waiting.partition fun (s, _) => (blocked s).isSome
    if ready.isEmpty then
      if let some l := later.findSome? fun (s, _) => blocked s then throwErrorAt l.goal "相手が消えた時の行き先が、一回りして終わらない"
    for (s, _) in ready do for l in moving do if l.state == s.getId then l.define r
    if (← get).messages.hasErrors then return #[]
    for (s, typed) in ready do followState r losses s typed
    if (← get).messages.hasErrors then return #[]
    waiting := later
  let full := (← getCurrNamespace) ++ r.owner.getId
  let alts ← states.mapM fun (s, _) => do
    `(Term.matchAltExpr| | .$(mkIdent (lower s.getId)):ident x => $(mkIdent (r.owner.getId ++ s.getId ++ `follow)) $r.remaps* x)
  r.define (r.owner.getId ++ `follow) r.owner.getId (← `(match $(mkIdent `s):ident with $alts:matchAlt*))
  (losses.filter (·.goal.getId != `forget)).mapM fun l => do
    let source := full ++ l.state
    let name := source ++ l.lost
    let label := ((← findDocString? (← getEnv) (source ++ l.field.getId)).map (·.trimAscii.toString)).getD l.field.getId.toString
    addDocStringCore name s!"{label}が消える"
    return { name, source := .state source, targets := #[if l.goal.getId == `gone then none else some (full ++ l.goal.getId)] }

private inductive FieldsRead
  | whole
  | fields (names : NameSet)
deriving Inhabited

private def FieldsRead.and : FieldsRead → FieldsRead → FieldsRead
  | .fields a, .fields b => .fields (b.foldl (·.insert ·) a)
  | _, _ => .whole

private partial def fieldsReadIn (env : Environment) (state : Name) (x : FVarId) (e : Expr) : FieldsRead :=
  let all (es : Array Expr) := es.foldl (fun r e => r.and (fieldsReadIn env state x e)) (.fields {})
  if !e.containsFVar x then .fields {} else match e with
  | .fvar _ => .whole
  | .mdata _ e => fieldsReadIn env state x e
  | .proj _ i s => if s.consumeMData == .fvar x then .fields (((getStructureFields env state)[i]?).elim {} ({} : NameSet).insert) else fieldsReadIn env state x s
  | .lam _ _ b _ => fieldsReadIn env state x b
  | .forallE _ t b _ => all #[t, b]
  | .letE _ _ v b _ => fieldsReadIn env state x (b.instantiate1 v)
  | .app .. => e.withApp fun f args => match f.constName?.bind env.getProjectionFnInfo? with
    | some info =>
      let field := f.constName!
      if field.getPrefix == state && (args[info.numParams]?).any (·.consumeMData == .fvar x) then
        FieldsRead.fields (({} : NameSet).insert field.componentsRev.head!) |>.and (all (args.eraseIdx! info.numParams))
      else all (args.push f)
    | none => match args.findIdx? (·.consumeMData == .fvar x) with
      | some major => if f.constName? != some (state ++ `casesOn) then .whole else match args[major + 1]? with
        | some taken => (fieldsTaken env state taken).and (all (args.extract (major + 1) args.size))
        | none => .whole
      | none => all (args.push f)
  | _ => .fields {}
where
  fieldsTaken (env : Environment) (state : Name) (taken : Expr) : FieldsRead := Id.run do
    let mut read : NameSet := {}
    let mut rest := taken
    for field in getStructureFields env state do
      let .lam _ _ body _ := rest | return .whole
      if body.hasLooseBVar 0 then read := read.insert field
      rest := body
    return .fields read

private def openedMatches (e : Expr) : MetaM Expr := do
  let opened ← Meta.transform e fun e => do
    if ← Meta.isProof e then return .done (mkConst ``True.intro)
    let .const n us := e.getAppFn | return .continue
    unless Meta.isMatcherCore (← getEnv) n do return .continue
    let some info := (← getEnv).find? n | return .continue
    let some value := info.value? | return .continue
    return .visit ((value.instantiateLevelParams info.levelParams us).beta e.getAppArgs)
  Core.betaReduce opened

private partial def fieldsWritten (s : Syntax) : Array Name :=
  if s.isOfKind ``Term.structInstField then #[s[0][0].getId] else s.getArgs.flatMap fieldsWritten

private def silentlyDropped (state transition binder : Name) (body : Syntax) : MetaM (Array Name) := do
  let env ← getEnv
  let some value := (env.find? transition).bind (·.value?) | return #[]
  Meta.lambdaTelescope value fun xs e => do
    let some x ← xs.findM? fun x => return (← x.fvarId!.getUserName) == binder | return #[]
    let types ← xs.mapM Meta.inferType
    let .fields read := types.foldl (fun r t => r.and (fieldsReadIn env state x.fvarId! t)) (fieldsReadIn env state x.fvarId! (← openedMatches e)) | return #[]
    let written := fieldsWritten body
    ((getStructureFields env state).filter fun f => !read.contains f && !written.contains f).filterM fun f => return !(← Meta.isProof (← Meta.mkProjection x f))

elab_rules : command
  | `($[$mdoc:docComment]? machine $m:ident $ps:bracketedBinder* where $items:machineItem*) => do
    let ns ← getCurrNamespace
    let full := ns ++ m.getId
    let rosters ← rostersOf ps
    let applied (x : Ident) : CommandElabM Term := if rosters.isEmpty then return ⟨x.raw⟩ else `($x $rosters*)
    let mut states : Array Name := #[]
    let mut stateFields : Array (Ident × Array Ident) := #[]
    let mut losses : Array Loss := #[]
    let within (c : CommandElabM Unit) : CommandElabM Unit := do
      elabCommand (← `(namespace $m)); try c finally elabCommand (← `(end $m))
    for item in items do
      if let `(machineItem| $[$doc:docComment]? state $s:ident $[$has:hasTraits]? $[where $given:stateField*]?) := item then
        let mut fs : Array (TSyntax ``modelField) := #[]
        for g in given.getD #[] do
          let f : TSyntax ``modelField := ⟨g.raw[0]⟩
          let named : Ident := ⟨f.raw[1]⟩
          fs := fs.push f
          if let some clause := g.raw[1].getArgs[0]? then
            if rosters.isEmpty then throwErrorAt clause "`lost` を書けるのは、名簿を受け取る machine だけ"
            let body : Term ← match clause[4].getArgs[0]? with
              | some b => pure ⟨b⟩
              | none => withRef clause[3] do return ⟨← `(Lean.Parser.Term.structInst| { })⟩
            losses := losses.push { state := s.getId, field := named, goal := ⟨clause[3]⟩, body }
        let ids : Array Ident := match has with
          | some h => match h with | `(hasTraits| has $ids:ident,*) => ids.getElems | _ => #[]
          | none => #[]
        let ts ← findTraits ids
        let fields := (← traitFields ids ts) ++ (← fs.mapM fieldBinder)
        within do
          elabCommand (← `(command| $[$doc:docComment]? structure $s $ps:bracketedBinder* where private $(mkIdent `mk):ident :: $fields*))
          giveTraits s ps ids ts
        stateFields := stateFields.push (s, fs.map fun f => ⟨f.raw[1]⟩)
        states := states.push s.getId
    if states.isEmpty then throwErrorAt m "machine には state が1つ以上要る"
    for l in losses do
      unless l.goal.getId == `gone || l.goal.getId == `forget || states.contains l.goal.getId do
        throwErrorAt l.goal "`{l.goal.getId}` は {m.getId} の状態ではない。`gone`、`forget`、状態のどれかを書く。状態: {states.toList}"
    let ctors ← states.mapM fun s => do
      let c := mkIdent (lower s); let t ← applied (mkIdent (m.getId ++ s))
      `(Command.ctor| | $c:ident (state : $t))
    elabCommand (← `(command| $[$mdoc:docComment]? inductive $m $ps:bracketedBinder* where $ctors*))
    let mut transitions : Array Transition := #[]
    for item in items do
      let `(machineItem| $[$doc:docComment]? $k:transitionKind $t:ident $bs:bracketedBinder* : $goals:destination|* $[$drops:dropsClause]? $body:declValSimple) := item | continue
      let ds : Array Ident := goals.getElems.map fun g => ⟨g.raw[1]⟩
      let names : Array (Option (TSyntax ``docComment)) := goals.getElems.map fun g => g.raw[0].getArgs[0]?.map (⟨·⟩)
      if ds.size == 1 then
        if let #[some name] := names then throwErrorAt name "行き先が1つの時は、表示名を `{t.getId}` の前に書く"
      else
        if let some doc := doc then throwErrorAt doc "行き先が2つ以上ある時は、表示名を行き先ごとに書く"
        for (d, name) in ds.zip names do if name.isNone then throwErrorAt d "`{d.getId}` へ行く時の表示名 `/-- … -/` が無い"
      let isEntry := ((k.raw.reprint.getD "").trimAscii == "entry")
      let mut targets : Array (Option Name) := #[]
      for d in ds do
        if d.getId == `gone then targets := targets.push none
        else if states.contains d.getId then targets := targets.push (some (full ++ d.getId))
        else throwErrorAt d "`{d.getId}` は {m.getId} の状態ではない。状態: {states.toList}"
      let taken := bs.filterMap fun b => match b with | `(bracketedBinder| ($_* : $ty:ident)) => some ty.getId | _ => none
      let source : Origin := match taken.find? states.contains with
        | some state => .state state
        | none => if taken.contains m.getId then .anyState else .nowhere
      let stateBinder := match source with
        | .state state => bs.findSome? fun b => match b with
          | `(bracketedBinder| ($x:ident $_* : $ty:ident)) => if ty.getId == state then some x.getId else none
          | _ => none
        | _ => none
      if isEntry && source != .nowhere then throwErrorAt t "entry は状態を受け取れない。transition と書く"
      if !isEntry && source == .nowhere then throwErrorAt t "transition は、出発する状態を引数に取る。どの状態からでも行けるなら、`{m.getId}` を取る"
      let bs ← bs.mapM fun (b : TSyntax ``bracketedBinder) => do
        if let `(bracketedBinder| ($xs* : $ty:ident)) := b then
          if ty.getId == m.getId then return ← `(bracketedBinder| ($xs* : $(← applied ty)))
        return ⟨← b.raw.replaceM fun x => do
          if x.isIdent && states.contains x.getId then return some (← applied ⟨x⟩) else return none⟩
      let t : Ident := match source with
        | .state s => mkIdentFrom t (s ++ t.getId)
        | .anyState => t
        | .nowhere => match ds with
          | #[d] => mkIdentFrom t (d.getId ++ t.getId)
          | _ => t
      let declName := full ++ t.getId
      let mut ret : Term := ⟨mkIdent `Unit⟩
      if let #[some only] := targets then ret ← applied (mkIdent only)
      else
        let next := mkIdent (t.getId ++ `Next)
        let cs ← (targets.zip names).mapM fun
          | (none, name) => `(Command.ctor| $[$name:docComment]? | $(mkIdent `gone):ident)
          | (some s, name) => do `(Command.ctor| $[$name:docComment]? | $(mkIdent (lower s)):ident (state : $(← applied (mkIdent s))))
        within do elabCommand (← `(command| inductive $next $ps:bracketedBinder* where $cs*))
        ret ← applied next
        unless targets.contains none do
          let alts ← targets.filterMapM fun tg => tg.mapM fun s => do
            let c := mkIdent (lower s)
            `(Term.matchAltExpr| | .$c:ident s => .$c:ident s)
          let any := mkIdent (t.getId ++ `Next ++ `any)
          within do elabCommand (← `(command| def $any $(← hidden rosters):bracketedBinder* (n : $ret) : $(← applied (mkIdent full)) := match n with $alts:matchAlt*))
      let errs := (← get).messages.hasErrors
      within do elabCommand (← `(command| $[$doc:docComment]? def $t:ident $(← hidden rosters):bracketedBinder* $bs:bracketedBinder* : $ret $body:declValSimple))
      let env ← getEnv
      let some info := env.find? declName | continue
      if !errs && (← get).messages.hasErrors then continue
      let declared : Array Ident := match drops with | some d => d.raw[1].getSepArgs.map (⟨·⟩) | none => #[]
      let dropped ← match source, stateBinder with
        | .state state, some x => if x.toString.startsWith "_" then pure #[] else liftTermElabM (silentlyDropped (full ++ state) declName x body)
        | _, _ => pure #[]
      let undeclared := (dropped.filter fun f => !declared.any (·.getId == f)).toList.map toString
      unless undeclared.isEmpty do throwErrorAt t "{", ".intercalate (undeclared.map (s!"`{·}`"))} を、読まずに捨てている。引き継ぐか、行き先の後に `drops {", ".intercalate (dropped.toList.map toString)}` と書く"
      for f in declared do unless dropped.contains f.getId do throwErrorAt f "`{f.getId}` は、黙って捨てていない。`drops` は要らない"
      if targets.size > 1 then
        let used := (info.value?.map (·.getUsedConstants)).getD #[]
        for (tg, d) in targets.zip ds do
          unless used.contains (arrival declName tg) do throwErrorAt d "`{d.getId}` へ行くと宣言しているが、本体では一度も行かない"
      transitions := transitions.push { name := declName, source := (match source with | .state s => .state (full ++ s) | other => other), targets }
    if !rosters.isEmpty && !(← get).messages.hasErrors then
      transitions := transitions ++ (← defineFollow { owner := m, names := rosters, canVanish := losses.any (·.goal.getId == `gone) } stateFields losses)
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
