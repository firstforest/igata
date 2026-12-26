import Lean
import Igata
/-! 常駐するコンパイラ。

標準ライブラリとエンジンは最初に一度だけ読む。`Game/` の各ファイルは、書き出しも読み直しもせず、
メモリの中で前のファイルに続けて検査する。直した行より前は検査し直さない。

* 幹: ほかのファイルから `import` されているファイル。順に続けて検査する。
* 葉: どこからも `import` されていないファイル(進め方、見た目、音)。幹の後に、並べて検査する。

上のファイルを直しても、下のファイルの結果が変わりえない時は、検査し直さずに前の結果を使う(「使い回し」の節)。

1行の命令を受け取り、結果を1行のJSONで返す。
* `build <出力先>`  … 変わった所を検査して、Cを書き出す。
* `settle <出力先>` … 使い回した分も、すべて検査し直して突き合わせる。次の命令が来たら途中でやめる。 -/
open Lean Elab Compiler.LCNF

/-- Lean本体の非公開の定数を使う。Leanの版を上げた時は、まずここを確かめる。 -/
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
  /-- 検査し直すたびに変わる番号 -/
  stamp : Nat
  /-- 出発点にした、前のファイルの番号。前のファイルの今の番号と違えば、古い内容の上で検査した結果 -/
  basis : Nat
  /-- 書き出すC -/
  code : String := ""

structure Source where
  name : Name
  text : String
  imports : Array Name
deriving Inhabited

def pathOf (n : Name) : System.FilePath := s!"Game/{n.getString!}.lean"

def readSource (n : Name) : IO Source := do
  let text ← IO.FS.readFile (pathOf n)
  let (hdr, _, _) ← Parser.parseHeader (Parser.mkInputContext text (pathOf n).toString)
  return { name := n, text, imports := (HeaderSyntax.imports hdr).map (·.module) }

def message (path : String) (m : Message) : IO Json := do
  return Json.mkObj [("file", path), ("line", m.pos.line), ("column", m.pos.column),
    ("severity", match m.severity with | .error => "error" | .warning => "warning" | .information => "info"),
    ("text", (← m.data.toString).trimAscii.toString)]

/-- 前のファイルまでの環境を、新しいファイルの出発点にする。前のファイルのコードは、外の関数として参照だけされる。 -/
def freshStart (env : Environment) (n : Name) : Environment :=
  let env := env.setMainModule n
  let env := impureExt.setState env {}
  let env := closedTermCacheExt.setState env {}
  (hidden% Lean.Compiler.LCNF.SimpleGroundExpr Lean.Compiler.LCNF.simpleGroundDeclExt).setState env {}

/-- 構文の部品のためにLean本体も読んでいるが、ゲームのwasmにLean本体は入れない。
特殊化した関数の使い回しの表を空にして、Lean本体の中の関数が選ばれないようにする。 -/
def withoutLeanCode (env : Environment) : Environment :=
  SimplePersistentEnvExtension.setState (hidden% Lean.Compiler.LCNF.Specialize Lean.Compiler.LCNF.Specialize.specCacheExt) env {}

def emit (n : Name) (env : Environment) : IO String := do
  let ctx : Core.Context := { fileName := "<emit>", fileMap := default }
  return (← (emitC n).toIO ctx { env }).1

/-- 1ファイルを検査する。`old` が同じ出発点の物なら、直した行より前は使い回す。 -/
def check (src : Source) (start : Environment) (basis : Nat) (old : Option Piece) (stamp : Nat) : IO Piece := do
  let t0 ← IO.monoMsNow
  let path := (pathOf src.name).toString
  let ictx := Parser.mkInputContext src.text path
  let (_, ps, hm) ← Parser.parseHeader ictx
  let old := old.filter (·.basis == basis)
  let start := (old.map (·.start)).getD (freshStart start src.name)
  let opts : Options := (Elab.async.set {} true).set `linter.all false
  let snap ← IO.processCommandsIncrementally ictx ps (Command.mkState start hm opts) (old.map (·.snap))
  let msgs := snap.commandState.messages
  let notes ← msgs.toArray.mapM (message path)
  let env := snap.commandState.env
  let ok := !msgs.hasErrors
  return { name := src.name, source := src.text, start, snap, env, ok, notes, ms := (← IO.monoMsNow) - t0, stamp, basis, code := ← if ok then emit src.name env else pure "" }

/-! ## モデルを読み取る -/

def isGame (env : Environment) (n : Name) : Bool := (env.getModuleIdxFor? n).isNone && (env.find? n).isSome

/-- 説明文の最初の行。`:` や `。` の手前までを見出しに使う。 -/
def label (env : Environment) (n : Name) : IO (Option String) := do
  let some d ← findDocString? env n | return none
  return some ((d.trimAscii.toString.splitOn "\n")[0]!.splitOn "。")[0]!

/-- 状態の型の指紋。型の定義が使う定数を、式や証明の条件までたどって混ぜる。
これが同じ時だけ、古い状態をそのまま新しいコードへ渡してよい。関数を含む型は渡せない。 -/
partial def fingerprint (env : Environment) (root : Name) : UInt64 × Bool :=
  let ((h, plain), _) := (go root).run {}
  (h, plain)
where
  go (n : Name) : StateM NameSet (UInt64 × Bool) := do
    if (← get).contains n || !isGame env n then return (hash n, true)
    modify (·.insert n)
    let some c := env.find? n | return (hash n, true)
    let mut h := mixHash (hash n) (hash c.type)
    let mut plain := true
    let mut deps := c.type.getUsedConstants
    match c with
    | .inductInfo i =>
      if let some s := getStructureInfo? env n then h := mixHash h (hash s.fieldNames)
      for ctor in i.ctors do
        if let some ci := env.find? ctor then
          h := mixHash h (mixHash (hash ctor) (hash ci.type))
          deps := deps ++ ci.type.getUsedConstants
          if hasFunctionField env ci.type then plain := false
    | .defnInfo d => h := mixHash h (hash d.value); deps := deps ++ d.value.getUsedConstants
    | .opaqueInfo d => h := mixHash h (hash d.value); deps := deps ++ d.value.getUsedConstants
    | _ => pure ()
    for d in deps do
      let (k, p) ← go d
      h := mixHash h k; plain := plain && p
    return (h, plain)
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

/-- 型の中に出てくるゲームの型と、その入れ方。 -/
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

/-- 図と画面に出す型の書き方。短い名前にして、名簿の添字は省く。 -/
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

/-- `machine` の外で、状態の値をじかに作っている関数を探す。見つかれば、図に載らない遷移があることになる。 -/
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

/-- 画面側が呼ぶ関数の、名前と型の約束。 -/
def contract : List (Name × String) := [
  (`Game.init, "UInt32 → Game.World"),
  (`Game.step, "Game.Tuning → Game.World → Igata.Input → Game.World × Array Game.Cue"),
  (`Game.look, "Game.Tuning → Game.World → FloatArray"),
  (`Game.heard, "Array Game.Cue → FloatArray"),
  (`Game.dump, "Game.World → String")]

def checkContract (us : Array Piece) : IO (Array Json) := do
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

/-! ## 使い回し

上のファイルが `old` から `new` に変わった時、下のファイル(検査した結果)をそのまま使ってよいかを決める。
次のすべてを満たす時だけ使い、1つでも外れたら、検査し直す。

1. 下のファイルの式が、型の変わった物や、無くなった物に届かない。
2. 加わった名前や無くなった名前と同じ綴りが、下のファイルに出てこない。
3. 下のファイルの式のうち、変わった関数に届く物が、新しい中身のもとでも、Leanの核(カーネル)の型検査に通る。
4. 下のファイルのCに、変わった関数の中身が展開されていない。呼び出し方と、結果についての推測も同じ。

3が型の保証、4が動きの保証になる。そのうえで、画面に出した後に `settle` が全体を検査し直して突き合わせる。 -/

def localConstants (env : Environment) : PersistentHashMap Name ConstantInfo := env.constants.map₂

def kind : ConstantInfo → Nat
  | .axiomInfo _ => 0 | .defnInfo _ => 1 | .thmInfo _ => 2 | .opaqueInfo _ => 3
  | .quotInfo _ => 4 | .inductInfo _ => 5 | .ctorInfo _ => 6 | .recInfo _ => 7

def knobText (env : Environment) : String := (toJson ((Igata.Model.knobs env).map fun k => (k.name, k.label, toJson k.lo, toJson k.hi, toJson k.default))).compress

structure Diff where
  old : Environment
  new : Environment
  /-- 中身だけが変わった定数 -/
  changed : NameSet := {}
  /-- 型が変わった、または無くなった定数。これに届く物は、必ず検査し直す -/
  broken : NameSet := {}
  /-- 加わった、または無くなった名前の、最後の部分。同じ綴りがソースにあれば、指す物が変わりうる -/
  words : Std.HashSet String := {}
  /-- `new` で変わった、または加わった定数 -/
  patch : Array ConstantInfo := #[]

/-- 状態を持つ型の作りまで含めて、型が同じか。 -/
def sameType (a b : PersistentHashMap Name ConstantInfo) (x y : ConstantInfo) : Bool :=
  kind x == kind y && x.levelParams == y.levelParams && x.type == y.type && match x, y with
    | .inductInfo i, .inductInfo j => i.ctors == j.ctors && i.ctors.all fun c => match a.find? c, b.find? c with
      | some p, some q => p.type == q.type
      | _, _ => false
    | _, _ => true

/-- 上のファイルの変わり方を調べる。構文やつまみのように、名前をたどっても影響が分からない物が変わっていれば `none`。 -/
def diff? (old new : Environment) : Option Diff := do
  if knobText old != knobText new then failure
  let a := localConstants old; let b := localConstants new
  let mut d : Diff := { old, new }
  let gone (n : Name) := a.contains n && !b.contains n
  let fresh (n : Name) := b.contains n && !a.contains n
  -- 新しい名前の中の名前(`burn` に対する `burn.Next`)は、外側の名前を書かないと使えない
  let word (inside : Name → Bool) (n : Name) (w : Std.HashSet String) : Std.HashSet String :=
    if n.isInternalDetail || inside n.getPrefix then w else match n with
      | .str _ s => w.insert s
      | _ => w
  for (n, x) in a do
    match b.find? n with
    | none =>
      if usesLean x || (Meta.isInstanceCore old n && !gone n.getPrefix) then failure
      d := { d with broken := d.broken.insert n, words := word gone n d.words }
    | some y =>
      if !sameType a b x y then
        if usesLean y || Meta.isInstanceCore new n then failure
        d := { d with broken := d.broken.insert n, patch := d.patch.push y }
      else if x.value? (allowOpaque := true) != y.value? (allowOpaque := true) then
        if usesLean y then failure
        d := if x.type.getForallBody.isSort then { d with broken := d.broken.insert n, patch := d.patch.push y }
          else { d with changed := d.changed.insert n, patch := d.patch.push y }
  for (n, y) in b do
    unless a.contains n do
      -- 新しい型に付いてくるインスタンスは、その型を書かないと使われない
      if usesLean y || (Meta.isInstanceCore new n && !fresh n.getPrefix) then failure
      d := { d with patch := d.patch.push y, words := word fresh n d.words }
  return d
where
  /-- 構文やマクロなど、Leanそのものを広げる定数か -/
  usesLean (c : ConstantInfo) : Bool := c.type.getUsedConstants.any (`Lean).isPrefixOf

def wordsOf (source : String) : Array String :=
  (source.split fun c => !(isIdRest c)).toArray.map (·.toString)

def uses (c : ConstantInfo) : Array Name :=
  match c.value? (allowOpaque := true) with
  | some v => c.type.getUsedConstants ++ v.getUsedConstants
  | none => match c with
    | .inductInfo i => c.type.getUsedConstants ++ i.ctors.toArray
    | _ => c.type.getUsedConstants

/-- `n` からたどれる所に、変わった定数があるか。 -/
partial def reaches (env : Environment) (changed : NameSet) (n : Name) : StateM (NameMap Bool) Bool := do
  if changed.contains n then return true
  if let some b := (← get).find? n then return b
  modify (·.insert n false)
  let some c := (localConstants env).find? n | return false
  for d in uses c do
    if ← reaches env changed d then
      modify (·.insert n true); return true
  return false

/-- 関数の中身が、使う側のCへ展開されうるか。 -/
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

/-- 名前の付いた関数そのものか。コンパイラが切り出した部品なら `false`。 -/
def isWhole (env : Environment) (n : Name) : Bool :=
  let n := match n with | .str p "_redArg" => p | .str p "_boxed" => p | n => n
  env.contains n

/-- 下のファイルのCが、変わった中身に左右されうるなら、そのわけを返す。 -/
def codeDepends (d : Diff) (mine : Array ConstantInfo) (env : Environment) : CoreM (Option String) := do
  -- 展開されうる関数をたどって、変わった中身に届くか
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
      let changed := d.changed.contains n
      if (← unfolds d.old n) || (← unfolds d.new n) then
        if changed then return some s!"{n} が展開される"
        todo := (uses c).toList ++ todo
      else if changed && !c.type.isForall then return some s!"{n} は定数"
  -- Cが実際に呼んでいる関数の、呼び出し方
  let (_, sigs) ← withEnv env do collectUsedDecls (← getLocalImpureDecls)
  for s in sigs do
    if (getSigCore? d.old impureSigExt s.name).isSome && (d.old.getModuleIdxFor? s.name).isNone && isGameName s.name then
      unless isWhole d.old s.name do return some s!"部品 {s.name} を使う"
      unless sameSignature d s.name do return some s!"{s.name} の呼び出し方が違う"
  return none
where isGameName (n : Name) : Bool := !(`Igata).isPrefixOf n

/-- 使い回せない理由。使い回せるなら `none`。 -/
def staleReason (d : Diff) (p : Piece) : IO (Option String) := do
  if let some w := (wordsOf p.source).find? d.words.contains then return some s!"「{w}」の指す物が変わりうる"
  let before := localConstants p.start
  let mine := (localConstants p.env).foldl (init := #[]) fun out n c => if before.contains n then out else out.push c
  let mut memo : NameMap Bool := {}
  let mut brokenMemo : NameMap Bool := {}
  let kernel := d.patch.foldl (hidden% Lean.Environment Lean.Kernel.Environment.add) p.env.toKernelEnv
  let patched := Environment.ofKernelEnv kernel
  for c in mine do
    let (hit, memo') := (reaches p.env d.broken c.name).run brokenMemo
    brokenMemo := memo'
    if hit then return some s!"{c.name} が、型の変わった物を使う"
    let (hit, memo') := (reaches p.env d.changed c.name).run memo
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
  trunk : Array Piece := #[]
  leaves : Array Piece := #[]
  /-- これまでに使った番号。0は、エンジンまでを読んだ所 -/
  stamp : Nat := 0
  /-- 最後に書き出したC -/
  written : NameMap String := {}
  model : Json := .null
  /-- `model` を読み取った時の、幹の最後の番号 -/
  modelStamp : Nat := 0
  fingerprint : UInt64 × Bool := (0, false)

/-- `ns` と、それを直接か間接に `import` しているファイル。 -/
partial def dependents (all : Array Source) (ns : Array Name) : Array Name :=
  let more := all.filterMap fun s => if !ns.contains s.name && s.imports.any ns.contains then some s.name else none
  if more.isEmpty then ns else dependents all (ns ++ more)

partial def order (all : Array Source) (todo : List Name) (done : Array Source) : Except String (Array Source) := do
  match todo with
  | [] => return done
  | _ =>
    let ready := todo.filter fun n => (all.find? (·.name == n)).any fun s => s.imports.all fun i => !(todo.contains i)
    if ready.isEmpty then throw s!"importが輪になっている: {todo}"
    -- 使われる所の少ない物を先に置く。よく使われる規則を直した時に、間に関係のないファイルが挟まらない
    let users (n : Name) := (dependents all #[n]).size
    let ready := (ready.map fun n => (users n, n)).toArray.qsort (fun a b => a.1 < b.1 || (a.1 == b.1 && Name.lt a.2 b.2)) |>.map (·.2)
    order all (todo.filter (!ready.contains ·)) (done ++ ready.filterMap fun n => all.find? (·.name == n))

def failure (notes : Array Json) : Json := Json.mkObj [("ok", false), ("notes", toJson notes)]
def stopped : Json := Json.mkObj [("stopped", true)]
def note (file text : String) : Json := Json.mkObj [("file", file), ("line", (0 : Nat)), ("column", (0 : Nat)), ("severity", "error"), ("text", text)]

/-- 終わるのを待つ。`stop` が真になったら、結果を待たずに `none` を返す。 -/
partial def await (stop : IO Bool) (t : Task (Except IO.Error α)) : IO (Option α) := do
  if ← IO.hasFinished t then return some (← IO.ofExcept t.get)
  if ← stop then return none
  IO.sleep 1
  await stop t

/-- `whole` なら、使い回しをせずにすべて検査し直す。`stop` が真になったら、何もしなかったことにしてやめる。
途中までの結果を残すと、ファイルごとに出発点がばらばらになり、次の使い回しができなくなる。 -/
def build (st : State) (out : System.FilePath) (whole : Bool) (stop : IO Bool) : IO (State × Json) := do
  let before := st
  let files ← System.FilePath.readDir "Game"
  let names := files.filterMap fun f => if f.fileName.endsWith ".lean" then some (`Game ++ .mkSimple (f.fileName.dropEnd 5).toString) else none
  let all ← (names.qsort Name.lt).mapM readSource
  let isTrunk (s : Source) := all.any (·.imports.contains s.name)
  let trunkSrc ← match order all (all.filter isTrunk |>.map (·.name)).toList #[] with
    | .error e => return (st, failure #[note "Game" e])
    | .ok o => pure o
  let leafSrc := all.filter (!isTrunk ·)
  let mut st := st
  -- 並びが変わったら、最初から
  if st.trunk.map (·.name) != trunkSrc.map (·.name) then st := { st with trunk := #[], leaves := #[] }
  let mut times : Array (String × Nat) := #[]
  let mut why : Array String := #[]
  let mut diff : Option (Nat × Nat × Option Diff) := none -- 古い出発点と新しい出発点の番号、その差
  -- 幹。`good` は、今の内容の上で順に検査できている所まで
  let mut good := 0
  let endOf (st : State) (k : Nat) : Environment × Nat := if k = 0 then (st.base, 0) else match st.trunk[k - 1]? with
    | some p => (p.env, p.stamp)
    | none => (st.base, 0)
  for i in [0:trunkSrc.size] do
    let s := trunkSrc[i]!
    let mut need := true
    if let some p := st.trunk[i]? then
      if p.source == s.text then
        let (env, stamp) := endOf st i
        if good == i && p.basis == stamp then need := false; good := i + 1
        else if !whole then
          -- 使い回しが続いている間は、最初に使い回したファイルの出発点と比べればよい
          let (first, now, nowStamp) := if good == i then (p, env, stamp) else ((st.trunk[good]?).getD p, (endOf st good).1, (endOf st good).2)
          if good == i || p.basis == (endOf st i).2 then
            unless diff.any fun (a, b, _) => a == first.basis && b == nowStamp do diff := some (first.basis, nowStamp, diff? first.start now)
            if let some (_, _, some d) := diff then
              match ← staleReason d p with
              | none => need := false
              | some r => why := why.push s!"{s.name}: {r}"
            else why := why.push s!"{s.name}: 上のファイルの構文かつまみが変わった"
    if need then
      -- ここまでに使い回したファイルも、順に検査し直してから進む
      for j in [good:i + 1] do
        let (env, basis) := endOf st j
        st := { st with stamp := st.stamp + 1 }
        let some u ← await stop (← IO.asTask (check trunkSrc[j]! env basis st.trunk[j]? st.stamp)) | return (before, stopped)
        times := times.push (u.name.toString, u.ms)
        if !u.ok then return (st, failure u.notes)
        st := { st with trunk := if j < st.trunk.size then st.trunk.set! j u else st.trunk.push u }
        good := j + 1
  -- 葉
  let mut again : Array Source := #[]
  for s in leafSrc do
    let mut need := true
    if let some p := st.leaves.find? (·.name == s.name) then
      if p.source == s.text then
        let (_, last) := endOf st trunkSrc.size
        if good == trunkSrc.size && p.basis == last then need := false
        else if !whole && (good == trunkSrc.size || p.basis == last) then
          let first := if good == trunkSrc.size then p else (st.trunk[good]?).getD p
          let (now, nowStamp) := endOf st good
          unless diff.any fun (a, b, _) => a == first.basis && b == nowStamp do diff := some (first.basis, nowStamp, diff? first.start now)
          if let some (_, _, some d) := diff then
            match ← staleReason d p with
            | none => need := false
            | some r => why := why.push s!"{s.name}: {r}"
          else why := why.push s!"{s.name}: 上のファイルの構文かつまみが変わった"
    if need then again := again.push s
  if !again.isEmpty then
    for j in [good:trunkSrc.size] do
      let (env, basis) := endOf st j
      st := { st with stamp := st.stamp + 1 }
      let some u ← await stop (← IO.asTask (check trunkSrc[j]! env basis st.trunk[j]? st.stamp)) | return (before, stopped)
      times := times.push (u.name.toString, u.ms)
      if !u.ok then return (st, failure u.notes)
      st := { st with trunk := st.trunk.set! j u }
      good := j + 1
    let (env, basis) := endOf st trunkSrc.size
    let mut tasks := #[]
    for s in again do
      st := { st with stamp := st.stamp + 1 }
      let k := st.stamp; let old := st.leaves.find? (·.name == s.name)
      tasks := tasks.push (← IO.asTask (check s env basis old k))
    let mut bad := #[]
    for t in tasks do
      let some u ← await stop t | return (before, stopped)
      times := times.push (u.name.toString, u.ms)
      if u.ok then st := { st with leaves := (st.leaves.filter (·.name != u.name)).push u } else bad := bad ++ u.notes
    if !bad.isEmpty then return (st, failure bad)
  -- 並びは、いつもファイル名の順にする
  st := { st with leaves := leafSrc.filterMap fun s => st.leaves.find? (·.name == s.name) }
  let us := st.trunk ++ st.leaves
  let extra ← checkContract us
  if !extra.isEmpty then return (st, failure extra)
  let t0 ← IO.monoMsNow
  let (env, last) := endOf st trunkSrc.size
  -- 使い回しがある間は、型の一覧も指紋も前と同じ。図の説明文などは、全体を検査し直した時に読み直す
  if good == trunkSrc.size && (st.model.isNull || st.modelStamp != last) then
    st := { st with model := ← modelJson env, modelStamp := last, fingerprint := fingerprint env `Game.World }
  let mut changed := #[]
  for u in us do
    if st.written.find? u.name != some u.code then
      IO.FS.writeFile (out / s!"{u.name}.c") u.code
      changed := changed.push u.name.toString
      st := { st with written := st.written.insert u.name u.code }
  times := times.push ("rest", (← IO.monoMsNow) - t0)
  let settled := good == trunkSrc.size && st.leaves.all (·.basis == last)
  return (st, Json.mkObj [("ok", true), ("notes", toJson (us.flatMap (·.notes))), ("changed", toJson changed),
    ("order", toJson (us.map (·.name.toString))), ("fingerprint", if st.fingerprint.2 then toJson (toString st.fingerprint.1) else Json.null),
    ("model", st.model), ("settled", settled), ("why", toJson why), ("ms", Json.mkObj (times.map fun (n, t) => (n, toJson t)).toList)])
end Serve

unsafe def main : IO Unit := do
  let some home := (← IO.appPath).parent >>= (·.parent) | throw (.userError "Leanの場所が分からない")
  initSearchPath home
  enableInitializersExecution
  let stdin ← IO.getStdin
  let stdout ← IO.getStdout
  let base ← importModules (loadExts := true) #[{ module := `Init }, { module := `Igata }] {} (trustLevel := 0)
  let mut st : Serve.State := { base := Serve.withoutLeanCode base }
  stdout.putStrLn "{\"ready\":true}"; stdout.flush
  -- 命令は別の糸で読む。全体の検査し直しの途中でも、次の命令が来たと分かる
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
