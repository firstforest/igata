import Lean.Elab.Tactic
import Igata.Chart
namespace Igata.Model
open Lean Meta Elab Tactic

private unsafe def flawInUnsafe (reading : Expr) : MetaM (Option Flaw) := do
  evalExpr (Option Flaw) (mkApp (mkConst ``Option [.zero]) (mkConst ``Flaw)) (← mkAppM ``Reading.flaw? #[reading])
@[implemented_by flawInUnsafe] private opaque flawIn (reading : Expr) : MetaM (Option Flaw)

private unsafe def linesInUnsafe (map : Expr) : MetaM (List String) :=
  evalExpr (List String) (mkApp (mkConst ``List [.zero]) (mkConst ``String)) map
@[implemented_by linesInUnsafe] private opaque linesIn (map : Expr) : MetaM (List String)

private def mapIn (reading : Expr) : MetaM (List String) := do
  for arg in reading.getAppArgs do
    if ← isDefEq (← inferType arg) (← mkAppM ``List #[mkConst ``String]) then return ← linesIn arg
  return []

private def placesOf (map : List String) : TacticM (Array String.Pos.Raw) := do
  let some start := (← getRef).getPos? | return #[]
  let source := (← getFileMap).source
  let mut rest := String.Pos.Raw.extract source start source.rawEndPos
  let mut place := start.byteIdx
  let mut places := #[]
  for line in map do
    let written := s!"\"{line}\""
    let before :: after@(_ :: _) := rest.splitOn written | return #[]
    unless places.isEmpty || before.all (fun c => c.isWhitespace || c = ',') do return #[]
    place := place + before.utf8ByteSize
    places := places.push ⟨place + 1⟩
    place := place + written.utf8ByteSize
    rest := written.intercalate after
  return places

private def report (map : List String) (flaw : Flaw) : TacticM Unit := do
  let places ← placesOf map
  let line (row : Nat) : String := map[row]?.getD ""
  let reportIn (row : Nat) (before here : String) (message : String) : TacticM Unit :=
    match places[row]? with
    | some place => let start := place.byteIdx + before.utf8ByteSize; logErrorAt (Syntax.ofRange ⟨⟨start⟩, ⟨start + here.utf8ByteSize⟩⟩) message
    | none => logError message
  match flaw with
  | .whole reason => logError s!"地図が読めない。{reason}"
  | .line row reason => reportIn row "" (line row) s!"地図の{row + 1}行目が読めない。{reason}\n{line row}"
  | .mark row column reason =>
    let (before, after) := (line row).toList.splitAt column
    reportIn row (.ofList before) (.ofList (after.take 1)) s!"地図の{row + 1}行目の{column + 1}文字目が読めない。{reason}\n{line row}"

elab "read_map" : tactic => do
  let goal ← instantiateMVars (← getMainTarget)
  let some reading := (goal.find? (·.isAppOfArity ``Reading.sound 2)).map (·.appArg!) | throwError "`(読んだ結果).sound` を確かめる所で使う"
  unless reading.hasFVar || reading.hasExprMVar do
    if let some flaw ← flawIn reading then
      report (← mapIn reading) flaw
      return ← admitGoal (← getMainGoal)
  evalTactic (← `(tactic| decide +kernel))
end Igata.Model
