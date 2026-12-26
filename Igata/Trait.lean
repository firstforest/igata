import Lean.Elab.Command
/-! 種類をまたぐ「性質」を書くための構文 `trait` と、性質を持たせる `has`。

`trait` は、欄と、その欄だけに触れる操作を1か所にまとめる。普通の型クラスに展開される。

* 欄     … 持つ側の構造体に、そのまま並ぶ。間に挟まる物はないので、実行時の費用はかからない。
* `action` … 性質ができること。型の `Self` は持つ側に置き換わる。自分の性質の欄しか見えず、触れない。

`structure 名前 has 性質, … where` か、`machine` の `state 名前 has 性質, … where` で持たせる。
欄、型クラスのインスタンス、`x.操作` と書くための別名が自動で付く。

欄を好きな値にする関数は、作らない。状態の外からできるのは、性質に書いた操作だけ。 -/
namespace Igata.Model
open Lean Elab Command Parser.Command
open Lean.Parser.Term (bracketedBinder)

/-- 操作の結果のどこに `Self` があるか。 -/
inductive Shape
  | self
  | option (s : Shape)
  | prod (a b : Shape)
  /-- `Self` を含まない。読むだけの操作 -/
  | plain
deriving Inhabited, Repr, BEq

structure Action where
  name : Name
  /-- 自分のほかに受け取る引数の数 -/
  arity : Nat
  shape : Shape
deriving Inhabited, Repr

structure Trait where
  name : Name
  fields : Array Name
  actions : Array Action
deriving Inhabited, Repr

initialize traitExt : SimplePersistentEnvExtension Trait (Array Trait) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

/-- どの型が、どの性質を持つか。 -/
initialize holderExt : SimplePersistentEnvExtension (Name × Array Name) (Array (Name × Array Name)) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := fun as => as.foldl (· ++ ·) #[] }

def traits (env : Environment) : Array Trait := traitExt.getState env
def holders (env : Environment) : Array (Name × Array Name) := holderExt.getState env

syntax modelField := atomic((docComment)? ident " : ") term (" := " term)?
syntax hasTraits := &" has " sepBy1(ident, ", ")
syntax traitAction := (docComment)? &"action " ident (ppSpace bracketedBinder)* " : " term Lean.Parser.Command.declValSimple
syntax traitItem := modelField <|> traitAction
/-- 種類をまたぐ性質を宣言する。 -/
syntax (docComment)? "trait " ident &" where" manyIndent(ppLine traitItem) : command
/-- 性質を持つ構造体を宣言する。 -/
syntax (docComment)? "structure " ident (ppSpace bracketedBinder)* hasTraits (&" where" manyIndent(ppLine modelField))? : command

private def isSelf (s : Syntax) : Bool := s.isIdent && s.getId == `Self
private def mentionsSelf (s : Syntax) : Bool := (s.find? isSelf).isSome

private partial def shapeOf (t : Term) : CommandElabM Shape := do
  if !mentionsSelf t then return .plain
  if isSelf t then return .self
  match t with
  | `(($t)) => shapeOf t
  | `(Option $t) => return .option (← shapeOf t)
  | `($a × $b) => return .prod (← shapeOf a) (← shapeOf b)
  | _ => throwErrorAt t "action の結果で Self を書けるのは、`Self`、`Option Self`、`Self × 型` の形だけ"

/-- 性質の欄の型を、その型を書いた場所での意味のまま使う。 -/
elab "fieldOf% " f:ident : term => do
  let .forallE _ _ t _ := (← getConstInfo (← resolveGlobalConstNoOverload f)).type | throwError "性質の欄ではない"
  if t.hasLooseBVars then throwError "性質の欄の型は、ほかの欄の値で変わってはいけない"
  return t

/-- 性質の操作を、持つ側の型で見た時の型。 -/
elab "actionOf% " f:ident α:term:max : term => do
  let info ← getConstInfo (← resolveGlobalConstNoOverload f)
  let α ← Term.elabType α
  let .forallE _ _ (.forallE _ _ t _) _ := info.type | throwError "性質の操作ではない"
  if t.hasLooseBVar 0 then throwError "性質の操作の型は、ほかの操作で変わってはいけない"
  return (t.lowerLooseBVars 1 1).instantiate1 α

def fieldBinder (f : TSyntax ``modelField) : CommandElabM (TSyntax ``structSimpleBinder) := do
  match f with
  | `(modelField| $[$d:docComment]? $n:ident : $t:term) => `(structSimpleBinder| $[$d:docComment]? $n:ident : $t)
  | `(modelField| $[$d:docComment]? $n:ident : $t:term := $v:term) => `(structSimpleBinder| $[$d:docComment]? $n:ident : $t := $v)
  | _ => throwErrorAt f "欄は「名前 : 型」の形で書く"

elab_rules : command
  | `($[$doc:docComment]? trait $t:ident where $items:traitItem*) => do
    let full := (← getCurrNamespace) ++ t.getId
    let self := mkIdent `Self; let α := mkIdent `α
    let mut fields : Array (TSyntax ``modelField) := #[]
    let mut acts : Array (TSyntax ``traitAction) := #[]
    for i in items do
      let i := i.raw[0]
      if i.isOfKind ``traitAction then acts := acts.push ⟨i⟩ else fields := fields.push ⟨i⟩
    let names := fields.map fun f => f.raw[1].getId
    let binders ← fields.mapM fieldBinder
    elabCommand (← `(namespace $t))
    let mut members ← fields.mapM fun f => do
      let `(modelField| $[$d:docComment]? $n:ident : $ty:term $[:= $_]?) := f | throwErrorAt f "欄は「名前 : 型」の形で書く"
      `(structSimpleBinder| $[$d:docComment]? $n:ident : $α → $ty)
    let mut actions : Array Action := #[]
    try
      elabCommand (← `(command| /-- この性質が見える範囲。持つ側の、ほかの欄は入らない -/ structure $self where $(mkIdent `mk):ident :: $binders*))
      for a in acts do
        let `(traitAction| $[$d:docComment]? action $n:ident $bs:bracketedBinder* : $r:term $body:declValSimple) := a | throwErrorAt a "action の書き方が違う"
        let some first := bs.toList.head? | throwErrorAt n "action は、最初に `(s : Self)` を受け取る"
        let `(bracketedBinder| ($s:ident : $sty:ident)) := first | throwErrorAt first "action は、最初に `(s : Self)` を受け取る"
        unless isSelf sty do throwErrorAt sty "action は、最初に `(s : Self)` を受け取る"
        let rest := bs.extract 1 bs.size
        let mut arity := 0
        for b in rest do
          let `(bracketedBinder| ($xs* : $ty)) := b | throwErrorAt b "action の引数は `(名前 : 型)` の形で書く"
          if mentionsSelf ty then throwErrorAt ty "Self を受け取れるのは、最初の引数だけ"
          arity := arity + xs.size
        let shape ← shapeOf r
        elabCommand (← `(command| $[$d:docComment]? @[inline] def $(mkIdentFrom n (`Self ++ n.getId)):ident $bs:bracketedBinder* : $r $body:declValSimple))
        let r' : Term := ⟨← r.raw.replaceM fun s => return if isSelf s then some α else none⟩
        members := members.push (← `(structSimpleBinder| $[$d:docComment]? $n:ident ($s : $α) $rest:bracketedBinder* : $r'))
        actions := actions.push { name := n.getId, arity, shape }
    finally elabCommand (← `(end $t))
    if (← get).messages.hasErrors then return
    elabCommand (← `(command| $[$doc:docComment]? class $t:ident ($α : Type) where $(mkIdent `mk):ident :: $members*))
    modifyEnv (traitExt.addEntry · { name := full, fields := names, actions })

def findTraits (ids : Array Ident) : CommandElabM (Array Trait) := ids.mapM fun i => do
  let n ← liftCoreM <| realizeGlobalConstNoOverloadWithInfo i
  let some t := (traits (← getEnv)).find? (·.name == n) | throwErrorAt i "`{i.getId}` は `trait` で宣言した性質ではない"
  return t

/-- 性質が持つ欄を、持つ側に並べる形にする。 -/
def traitFields (ids : Array Ident) (ts : Array Trait) : CommandElabM (Array (TSyntax ``structSimpleBinder)) := do
  let mut out := #[]
  for i in ids, t in ts do
    for f in t.fields do
      out := out.push (← `(structSimpleBinder| $(mkIdentFrom i f):ident : fieldOf% $(mkIdentFrom i (`_root_ ++ t.name ++ `Self ++ f))))
  return out

/-- 性質の側に書いた説明を、持つ側にも付ける。図の見出しになる。 -/
private def copyDoc (source target : Name) : CommandElabM Unit := do
  let env ← getEnv
  if env.contains target then if let some d ← findDocString? env source then addDocStringCore target d

private partial def lift (put : Term → CommandElabM Term) (r : Term) : Shape → CommandElabM Term
  | .plain => return r
  | .self => put r
  | .option s => do `(match $r:term with | some x => some $(← lift put (← `(x)) s) | none => none)
  | .prod a b => do `(match $r:term with | (x, y) => ($(← lift put (← `(x)) a), $(← lift put (← `(y)) b)))

/-- 宣言し終えた型 `s` に、性質のインスタンスと、`x.操作` の別名を付ける。 -/
def giveTraits (s : Ident) (bs : Array (TSyntax ``bracketedBinder)) (ids : Array Ident) (ts : Array Trait) : CommandElabM Unit := do
  let full := (← getCurrNamespace) ++ s.getId
  unless (← getEnv).contains full do return
  let mut args : Array Term := #[]
  let mut implicit := #[]
  for b in bs do
    let `(bracketedBinder| ($xs* : $ty)) := b | throwErrorAt b "引数は `(名前 : 型)` の形で書く"
    let xs : Array Ident := xs.map fun x => ⟨x.raw⟩
    args := args ++ xs.map fun x => ⟨x.raw⟩
    implicit := implicit.push (← `(bracketedBinder| {$xs* : $ty}))
  let ty : Term ← if args.isEmpty then pure ⟨s.raw⟩ else `($s $args*)
  let it := mkIdent `it
  for i in ids, t in ts do withRef i do
    let cls := mkIdentFrom i (`_root_ ++ t.name)
    let dot (x : Name) (f : Name) : Term := ⟨mkIdent (x ++ f)⟩
    let view : Term ← `($(mkIdent (`_root_ ++ t.name ++ `Self ++ `mk)) $(t.fields.map (dot `it))*)
    let put (r : Term) : CommandElabM Term := do
      let fs := t.fields.map mkIdent
      let vs ← t.fields.mapM fun f => `($(mkIdent (`_root_ ++ t.name ++ `Self ++ f)) r)
      `(let r := $r; { $it:ident with $[$fs:ident := $vs],* })
    let gets ← t.fields.mapM fun f => `(fun ($it : $ty) => $(dot `it f))
    -- 操作は、小さな関数のままにする。大きな関数の中へ展開すると、値をその場で書き換えられず、作り直しになる。
    -- 使う側のコードに中身が入らないので、操作の中身を直しても、使う側は作り直さずに済む
    for a in t.actions do
      let xs ← (Array.range a.arity).mapM fun k => return mkIdent (.mkSimple s!"x{k}")
      let call ← `($(mkIdent (`_root_ ++ t.name ++ `Self ++ a.name)) $view $xs*)
      let body ← `(fun ($it : $ty) $xs:ident* => $(← lift put call a.shape))
      let own := mkIdent (s.getId ++ a.name)
      let type ← `(actionOf% $(mkIdentFrom i (`_root_ ++ t.name ++ a.name)) $ty)
      elabCommand (← `(command| def $own:ident $implicit:bracketedBinder* : $type := $body))
      copyDoc (t.name ++ a.name) ((← getCurrNamespace) ++ own.getId)
    let acts ← t.actions.mapM fun a => `(@$(mkIdent (s.getId ++ a.name)) $(args.map fun _ => ⟨mkHole s⟩)*)
    let inst := mkIdent (s.getId ++ .mkSimple s!"inst{t.name.getString!}")
    elabCommand (← `(command| @[always_inline, inline] instance $inst:ident $implicit:bracketedBinder* : $cls $ty := $(mkIdent (`_root_ ++ t.name ++ `mk)) $gets* $acts*))
    for f in t.fields do copyDoc (t.name ++ `Self ++ f) (full ++ f)
  modifyEnv (holderExt.addEntry · (full, ts.map (·.name)))

elab_rules : command
  | `($[$doc:docComment]? structure $s:ident $bs:bracketedBinder* has $ids:ident,* $[where $fs:modelField*]?) => do
    let ts ← findTraits ids.getElems
    let fields := (← traitFields ids.getElems ts) ++ (← (fs.getD #[]).mapM fieldBinder)
    elabCommand (← `(command| $[$doc:docComment]? structure $s:ident $bs:bracketedBinder* where $(mkIdent `mk):ident :: $fields*))
    giveTraits s bs ids.getElems ts

end Igata.Model
