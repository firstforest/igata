import Lean.Elab.Command
import Igata.Stage
namespace Igata.Model
open Lean Elab Command Parser Parser.Command

inductive Kind | move | across | step | press | hold | aim | hover
deriving BEq

private def Kind.name : Kind → String | .move => "move" | .across => "across" | .step => "step" | .press => "press" | .hold => "hold" | .aim => "aim" | .hover => "hover"

structure Source where
  written : String
  signals : List String
  fits : List Kind
  sameFingerAs : List String := []

private def sides (kind : String) : List String := ["Left", "Right", "Up", "Down"].map (kind ++ ·)

def sources : List Source :=
  let keys := "ABCDEFGHIJKLMNOPQRSTUVWXYZ".toList.map (s!"Key{·}") ++ (List.range 10).map (s!"Digit{·}")
    ++ sides "Arrow" ++ ["Enter", "Space", "Backspace", "Escape", "Tab", "ShiftLeft", "ShiftRight"]
  [ { written := "arrows", signals := sides "Arrow", fits := [.move, .across, .step] },
    { written := "wasd", signals := ["KeyA", "KeyD", "KeyW", "KeyS"], fits := [.move, .across, .step] },
    { written := "drag", signals := sides "Drag", fits := [.move, .across], sameFingerAs := ["pointer"] },
    { written := "swipe", signals := sides "Swipe", fits := [.step], sameFingerAs := ["pointer", "leftButton"] },
    { written := "rightSide", signals := ["RightSide"], fits := [.press, .hold], sameFingerAs := ["pointer"] },
    { written := "pointer", signals := ["Pointer"], fits := [.aim], sameFingerAs := ["drag", "swipe", "rightSide", "leftButton"] },
    { written := "leftButton", signals := ["LeftButton"], fits := [.aim], sameFingerAs := ["pointer", "swipe"] },
    { written := "rightButton", signals := ["RightButton"], fits := [.aim] },
    { written := "mouse", signals := ["MouseOver"], fits := [.hover] } ]
    ++ keys.map fun k => { written := k.decapitalize, signals := [k], fits := [.press, .hold] }

private def Kind.sides : Kind → List String
  | .move | .step => ["left", "right", "up", "down"]
  | .across => ["left", "right"]
  | .press | .hold | .aim | .hover => []

private def Source.usedBy (s : Source) (kind : Kind) : Source := if kind == .across then { s with signals := s.signals.take 2 } else s

def keyName (signal : String) : String :=
  if signal == "Escape" then "Esc" else ((signal.dropPrefix "Key").toString.dropPrefix "Digit").toString

private def linesOf (kind : Kind) (name label : String) (chosen : List Source) : List String :=
  let written := " ".intercalate (chosen.map (·.written))
  let line (name : String) (signals : List String) := s!"{name}\t{label}\t{written}\t{" ".intercalate signals}\t{kind.name}"
  if kind.sides.isEmpty then [line name (chosen.flatMap (·.signals))]
  else kind.sides.zipIdx.map fun (side, k) => line s!"{name}.{side}" (chosen.filterMap (·.signals[k]?))

private def named (names : List String) : List Source := sources.filter fun s => names.contains s.written

def linesOfUi : List String :=
  linesOf .step "ui.move" "選択を動かす" (named ["arrows", "wasd"]) ++ linesOf .press "ui.accept" "決める" (named ["enter", "space"])

private def sameKeys (ui actions : List String) : List (UInt32 × UInt32) :=
  let signals (line : String) : List String := ((line.splitOn "\t")[3]?.getD "").splitOn " "
  ui.zipIdx.map fun (line, place) => (Input.signal place, Input.bitsOf (fun (other, k) => if (signals other).any (signals line).contains then Input.signal (ui.length + k) else 0) actions.zipIdx)

def mostSignals : Nat := 31

syntax action := atomic((docComment)? ident " : ") ident " := " sepBy1(ident, ", ")
syntax (docComment)? "actions " ident &" where" manyIndent(ppLine action) : command

private def kindOf (k : Ident) : CommandElabM Kind :=
  match k.getId with
  | `Move => return .move
  | `Across => return .across
  | `Step => return .step
  | `Press => return .press
  | `Hold => return .hold
  | `Aim => return .aim
  | `Hover => return .hover
  | other => throwErrorAt k "`{other}` という種類は無い。使えるのは Move, Across, Step, Press, Hold, Aim, Hover"

elab_rules : command
  | `($[$doc:docComment]? actions $m:ident where $rows:action*) => do
    let mut fields := #[]
    let mut reads : Array Term := #[]
    let mut lines := linesOfUi
    let mut taken : Array (String × Name) := #[]
    let mut before : Array (String × Name) := #[]
    let mut presses : Array (Ident × Nat × String) := #[]
    let mut helds := #[]
    let mut heldBits := #[]
    let mut pointed ← `(Input.touch)
    let held := mkIdent (m.getId ++ `Held)
    for a in rows do
      let `(action| $[$d:docComment]? $n:ident : $k:ident := $ss:ident,*) := a | throwErrorAt a "「名前 : 種類 := 入力, 入力」の形で書く"
      let some d := d | throwErrorAt n "操作の表示名 `/-- … -/` が無い"
      let kind ← kindOf k
      let mut chosen : List Source := []
      for s in ss.getElems do
        let some source := (sources.find? (·.written == s.getId.toString)).map (·.usedBy kind) | throwErrorAt s "`{s.getId}` という入力は無い"
        unless source.fits.contains kind do
          throwErrorAt s "`{s.getId}` は `{k.getId}` に割り当てられない。使えるのは {", ".intercalate ((sources.filter (·.fits.contains kind)).map (·.written))}"
        for signal in source.signals do
          if let some (_, owner) := taken.find? (·.1 == signal) then throwErrorAt s "`{s.getId}` は、もう `{owner}` に使っている"
          taken := taken.push (signal, n.getId)
        if let some (other, owner) := before.find? (source.sameFingerAs.contains ·.1) then throwErrorAt s "`{s.getId}` は、`{owner}` の `{other}` と同じ指を使う"
        before := before.push (source.written, n.getId)
        chosen := chosen ++ [source]
      let place := lines.length
      lines := lines ++ linesOf kind n.getId.toString ((labelOf (← getDocStringText d)).replace "\t" " ") chosen
      let c := mkIdent (held.getId ++ n.getId)
      let (type, read) ← match kind with
        | .move => pure (← `(Vec2), ← `(Input.move i $(quote place)))
        | .across => pure (← `(Option LeftRight), ← `(Input.across i $(quote place)))
        | .step => pure (← `(Option Dir), ← `(Input.step i $(quote place)))
        | .press => pure (← `(Bool), ← `(Input.press i $(quote place)))
        | .hold => pure (← `(Option Holding), ← `(Input.hold i $(quote place)))
        | .aim => pure (← `(Option Aimed), ← `(Input.aim i $(quote place)))
        | .hover => pure (← `(Option OnScreen), ← `(Input.hover i $(quote place)))
      fields := fields.push (← `(structSimpleBinder| $d:docComment $n:ident : $type))
      reads := reads.push read
      if kind == .press then presses := presses.push (n, place, keyName (((chosen.head?.bind (·.signals.head?))).getD ""))
      if kind == .press || kind == .hold || kind == .aim || kind == .hover then
        helds := helds.push (← `(ctor| | $n:ident))
        if chosen.any (·.written == "pointer") then
          pointed ← `(Input.touch ||| Input.signal $(quote place))
          heldBits := heldBits.push (← `(Term.matchAltExpr| | $c:ident => $pointed))
        else heldBits := heldBits.push (← `(Term.matchAltExpr| | $c:ident => Input.signal $(quote place)))
      else if kind == .across then
        helds := helds.push (← `(ctor| | $n:ident (side : LeftRight)))
        heldBits := heldBits.push (← `(Term.matchAltExpr| | $c:ident side => Input.fourWay $(quote place) side.dir))
      else
        helds := helds.push (← `(ctor| | $n:ident (dir : Dir)))
        heldBits := heldBits.push (← `(Term.matchAltExpr| | $c:ident dir => Input.fourWay $(quote place) dir))
    if lines.length > mostSignals then throwErrorAt m "操作が多すぎる。4方向を4つ、横を2つ、押す物を1つと数えて、{mostSignals - linesOfUi.length}まで"
    let ui := mkIdent `ui
    let same ← (sameKeys linesOfUi (lines.drop linesOfUi.length)).foldlM (init := ← `((0 : UInt32))) fun all (key, others) =>
      `($all ||| if $ui &&& $(quote key.toNat) != 0 then $(quote others.toNat) else 0)
    elabCommand (← `(command| $[$doc:docComment]? structure $m where $(mkIdent `mk):ident :: $fields*))
    elabCommand (← `(command| instance : Actions $m where
      read i := ⟨$reads,*⟩
      sameKeysAs := fun $ui => $same))
    elabCommand (← `(command| inductive $held where $helds*))
    elabCommand (← `(command| instance : Holds $held where
      pointed := $pointed
      bits k := match k with $heldBits:matchAlt*))
    let press := mkIdent (m.getId ++ `Press)
    let ctors ← presses.mapM fun (n, _, _) => `(ctor| | $n:ident)
    elabCommand (← `(command| inductive $press where $ctors*))
    unless presses.isEmpty do
      let bits ← presses.mapM fun (n, place, _) => `(Term.matchAltExpr| | $(mkIdent (press.getId ++ n.getId)):ident => Input.signal $(quote place))
      let keys ← presses.mapM fun (n, _, key) => `(Term.matchAltExpr| | $(mkIdent (press.getId ++ n.getId)):ident => $(quote key))
      elabCommand (← `(command| instance : Shortcuts $press where
        bits k := match k with $bits:matchAlt*
        key k := match k with $keys:matchAlt*))
    elabCommand (← `(command| @[export $(mkIdent `game_actions):ident]
      def $(mkIdent (m.getId ++ `listed)) (_ : Unit) : String := $(quote ("\n".intercalate lines))))
end Igata.Model
