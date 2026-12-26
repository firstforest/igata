import Lean.Elab.Command
import Igata.Trait
/-! ドメインモデルを書くための構文 `machine`。

`machine` は普通のLeanの型と関数に展開されるだけで、型の保証は弱まらない。

* `state`      … 状態。1つの状態が1つの構造体になる。値を作れるのは、この `machine` と同じファイルの中だけ。
                 `state 名前 has 性質, …` で、`trait` で宣言した性質を持たせる。性質の操作は、同じ状態に留まる。
* `transition` … 遷移。行き先は型に書いた状態だけで、他の状態を返すとコンパイルエラーになる。
                 書いたのに本体が一度も行かない行き先も、エラーになる。
* `entry`      … 外から状態に入る口。

図(`model.md` と画面の図)は、この宣言から自動で作る。 -/
namespace Igata.Model
open Lean Elab Command Parser Parser.Command

/-- 1つの遷移。行き先の `none` は「消える」。 -/
structure Transition where
  name : Name
  source : Option Name
  targets : Array (Option Name)
deriving Inhabited, Repr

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

declare_syntax_cat machineItem (behavior := both)
syntax (docComment)? &"state " ident (hasTraits)? (&" where" manyIndent(ppLine modelField))? : machineItem
syntax transitionKind := &"transition " <|> &"entry "
syntax (docComment)? transitionKind ident (ppSpace bracketedBinder)* " : " sepBy1(ident, " | ") Lean.Parser.Command.declValSimple : machineItem
/-- 状態と遷移をまとめて宣言する。 -/
syntax (docComment)? "machine " ident &" where" manyIndent(ppLine machineItem) : command

private def lower (n : Name) : Name :=
  .mkSimple (n.getString!.decapitalize)

elab_rules : command
  | `($[$mdoc:docComment]? machine $m:ident where $items:machineItem*) => do
    let ns ← getCurrNamespace
    let full := ns ++ m.getId
    let mut states : Array Name := #[]
    let within (c : CommandElabM Unit) : CommandElabM Unit := do
      elabCommand (← `(namespace $m)); try c finally elabCommand (← `(end $m))
    -- 状態ごとの構造体
    for item in items do
      if let `(machineItem| $[$doc:docComment]? state $s:ident $[$has:hasTraits]? $[where $fs:modelField*]?) := item then
        let ids : Array Ident := match has with
          | some h => match h with | `(hasTraits| has $ids:ident,*) => ids.getElems | _ => #[]
          | none => #[]
        let ts ← findTraits ids
        let fields := (← traitFields ids ts) ++ (← (fs.getD #[]).mapM fieldBinder)
        within do
          elabCommand (← `(command| $[$doc:docComment]? structure $s where private $(mkIdent `mk):ident :: $fields*))
          giveTraits s #[] ids ts
        states := states.push s.getId
    if states.isEmpty then throwErrorAt m "machine には state が1つ以上要る"
    -- どれか1つの状態にいる、という直和型
    let ctors ← states.mapM fun s => do
      let c := mkIdent (lower s); let t := mkIdent (m.getId ++ s)
      `(Command.ctor| | $c:ident (state : $t))
    elabCommand (← `(command| $[$mdoc:docComment]? inductive $m where $ctors*))
    -- 遷移
    let mut transitions : Array Transition := #[]
    for item in items do
      let `(machineItem| $[$doc:docComment]? $k:transitionKind $t:ident $bs:bracketedBinder* : $ds:ident|* $body:declValSimple) := item | continue
      let isEntry := ((k.raw.reprint.getD "").trimAscii == "entry")
      let mut targets : Array (Option Name) := #[]
      for d in ds.getElems do
        if d.getId == `gone then targets := targets.push none
        else if states.contains d.getId then targets := targets.push (some (full ++ d.getId))
        else throwErrorAt d "`{d.getId}` は {m.getId} の状態ではない。状態: {states.toList}"
      -- 出発点は、最初に状態を受け取る引数の型から読む。遷移はその状態の名前空間に置くので、`e.hurt` と書ける
      let mut source : Option Name := none
      for b in bs do
        if let `(bracketedBinder| ($_* : $ty:ident)) := b then
          if source.isNone && states.contains ty.getId then source := some ty.getId
      if isEntry && source.isSome then throwErrorAt t "entry は状態を受け取れない。transition と書く"
      if !isEntry && source.isNone then throwErrorAt t "transition は、出発する状態を引数に取る"
      let t : Ident := match source with
        | some s => mkIdentFrom t (s ++ t.getId)
        | none => match ds.getElems with
          | #[d] => mkIdentFrom t (d.getId ++ t.getId) -- 入口は、入る状態の名前空間に置く
          | _ => t
      let declName := full ++ t.getId
      let mut ret : Term := ⟨mkIdent `Unit⟩
      if let #[some only] := targets then ret := mkIdent only
      else
        let next := mkIdent (t.getId ++ `Next)
        let cs ← targets.mapM fun
          | none => `(Command.ctor| | $(mkIdent `gone):ident)
          | some s => `(Command.ctor| | $(mkIdent (lower s)):ident (state : $(mkIdent s)))
        within do elabCommand (← `(command| /-- この遷移が行ける先 -/ inductive $next where $cs*))
        ret := next
        unless targets.contains none do
          let alts ← targets.filterMapM fun tg => tg.mapM fun s => do
            let c := mkIdent (lower s)
            `(Term.matchAltExpr| | .$c:ident s => .$c:ident s)
          let any := mkIdent (t.getId ++ `Next ++ `any)
          within do elabCommand (← `(command| /-- 行き先をまとめて1つの型にする -/ def $any (n : $next) : $(mkIdent full) := match n with $alts:matchAlt*))
      let errs := (← get).messages.hasErrors
      within do elabCommand (← `(command| $[$doc:docComment]? def $t:ident $bs:bracketedBinder* : $ret $body:declValSimple))
      let env ← getEnv
      let some info := env.find? declName | continue
      if !errs && (← get).messages.hasErrors then continue
      if targets.size > 1 then
        let used := (info.value?.map (·.getUsedConstants)).getD #[]
        for (tg, d) in targets.zip ds.getElems do
          let c := declName ++ `Next ++ (match tg with | none => `gone | some s => lower s)
          unless used.contains c do throwErrorAt d "`{d.getId}` へ行くと宣言しているが、本体では一度も行かない"
      transitions := transitions.push { name := declName, source := source.map (full ++ ·), targets }
    modifyEnv (machineExt.addEntry · { name := full, states := states.map (full ++ ·), transitions })

/-- 型の中に出てくる、まだ文字にできない型を、中身が先になる順で集める。 -/
private partial def unprintable (top n : Name) : StateT (NameSet × Array Name) TermElabM Unit := do
  if n.getRoot != top || (← get).1.contains n then return
  modify fun s => (s.1.insert n, s.2)
  let env ← getEnv
  let some c := env.find? n | return
  match c with
  | .inductInfo i =>
    if ← Meta.isProp i.type.getForallBody then return
    let known ← Meta.forallTelescope i.type fun xs _ => do
      return (← Meta.synthInstance? (← Meta.mkAppM ``Repr #[mkAppN (← Meta.mkConstWithFreshMVarLevels n) xs])).isSome
    if known then return
    for ctor in i.ctors do
      for d in ((env.find? ctor).map (·.type.getUsedConstants)).getD #[] do unprintable top d
    if i.type.getForallBody.isProp then return
    modify fun s => (s.1, s.2.push n)
  | .defnInfo d => if d.type.isSort then for d in d.value.getUsedConstants do unprintable top d
  | _ => return

/-- その型と、中に出てくるすべての型に、文字にする方法(`Repr`)を付ける。 -/
elab "printable " m:ident : command => do
  let root ← liftCoreM <| realizeGlobalConstNoOverload m
  let (_, _, names) ← liftTermElabM <| (unprintable root.getRoot root).run ({}, #[])
  for n in names do elabCommand (← `(deriving instance Repr for $(mkIdent (`_root_ ++ n))))

end Igata.Model
