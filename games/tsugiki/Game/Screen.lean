import Game.Paint
import Game.Actions
namespace Game
open Igata Ui

variable [Tuning]

/-- 庭ですること -/
inductive TendAct
  | reach (hand : Hand)
  | graft (spot : Spot) (part : Part)
  | uproot (spot : Spot)
  | turnPage (page : Nat)
  | depart

def treeWidth : Float := 900
def rowHeight : Float := 64

def sapAt (sap : Sap) : Twig n → Address n → Sap
  | .graft .., .here | .bud, _ => sap
  | .graft p l _, .under .left rest => sapAt (sap.below p) l rest
  | .graft p _ r, .under .right rest => sapAt (sap.below p) r rest

def rootHeight : Float := 30

def Spot.stem (s : Spot) (width : Float) : Vec2 :=
  let toRoot := -(rowHeight + rootHeight) / 2
  match last s.address, s.limb with
  | some .left, _ => ⟨width / 2, -rowHeight⟩
  | some .right, _ => ⟨-width / 2, -rowHeight⟩
  | none, .left => ⟨width, toRoot⟩
  | none, .middle => ⟨0, toRoot⟩
  | none, .right => ⟨-width, toRoot⟩
where
  last : {n : Nat} → Address n → Option Side
    | _, .here => none
    | _, .under side .here => some side
    | _, .under _ rest => last rest

def twigLine (center stem : Vec2) (color : Color) : Draw Unit :=
  let dir := stem.unit
  Draw.segment center (center + stem - dir * (18 : Float)) 3 color

def cell (g : Garden) (hand : Hand) (width : Float) (spot : Spot) : Ui TendAct Unit :=
  let size : Vec2 := ⟨width, rowHeight⟩
  let stem := spot.stem width
  match g.tree.at spot, hand with
  | .absent, _ => picture size fun _ => pure ()
  | .bud, .holding part =>
    button (.graft spot part) do
      picture size fun center => do
        twigLine center stem (leaf.fade 0.7)
        Draw.circle center 13 ground
        Draw.circle center 13 leaf 2.5
        Draw.text "+" center 18 leaf
  | .bud, _ => picture size fun center => do
      twigLine center stem (bark.fade 0.3)
      Draw.circle center 5 (leaf.fade 0.6)
  | .grafted p, _ =>
    let act : TendAct := match hand with
      | .holding part => .graft spot part
      | .regarding old => .reach (if old = spot then .empty else .regarding spot)
      | .empty => .reach (.regarding spot)
    button act do
      picture size fun center => do
        twigLine center stem bark
        if hand = .regarding spot then Draw.circle center 22 bloomed
        drawPart p center 17 panel paper

def treeUi (g : Garden) (hand : Hand) : Ui TendAct Unit :=
  column (gap := 0) do
    picture ⟨treeWidth, rootHeight⟩ fun center => do
      Draw.circle center 14 bark
      Draw.text "根" center 14 paper
    for depth in [0, 1, 2, 3] do
      let spots := Spot.row depth
      row (gap := 0) do
        for spot in spots do cell g hand (treeWidth / spots.length.fastFloat) spot

def small (label : String) (color : Color) (width : Float := 150) : Ui Empty Unit :=
  frame ⟨width, 32⟩ (fill := panel) (edge := color) (round := 8) do text label 15 color

/-- 段ごとの、条件の重さ -/
def Need.amounts (need : Need) : String :=
  let each := [0, 1, 2, 3].map fun depth =>
    let goal := (({ Sap.root with depth }).goal need).val
    match need with | .unhurt | .still => (goal + 59) / 60 | _ => goal
  let (what, unit) := match need with
    | .xp => ("経験値をためる", "") | .kills => ("敵を倒す", "体") | .unhurt => ("傷つかずにいる", "秒")
    | .fruit => ("木の実を拾う", "個") | .still => ("立ち止まる", "秒")
  s!"{what}  上の段から {"・".intercalate (each.map toString)}{unit}"

def explain (g : Garden) (hand : Hand) : Ui TendAct Unit :=
  let words (p : Part) (need : String) : Ui TendAct Unit :=
    column (gap := 7) do
      text s!"{p.skill.label}: {p.skill.about}" 17 paper
      text s!"解放条件: {need}" 15 p.need.color
  frame ⟨900, 58⟩ (fill := ink) (edge := rim) (round := 10) do
    match hand with
    | .empty => text "下の部品を選んで、木の芽を押すと継げる" 16 mist
    | .holding p => words p p.need.amounts
    | .regarding spot =>
      match g.tree.at spot with
      | .absent | .bud => text "下の部品を選んで、木の芽を押すと継げる" 16 mist
      | .grafted p =>
        let sap := sapAt .root (g.tree.get spot.limb) spot.address
        row (gap := 20) do
          words { p with skill := sap.skill p } (p.need.about (sap.goal p.need).val)
          button (.uproot spot) do small "先の枝ごと抜く" fruitRed

def perPage : Nat := 32

def pile (hand : Hand) (p : Part) (count : Nat) : Ui TendAct Unit :=
  let held := hand = .holding p
  button (.reach (if held then .empty else .holding p)) do
    frame ⟨48, 44⟩ (fill := if held then lit else panel) (edge := if held then bloomed else panel) (round := 8) do
      picture ⟨44, 40⟩ fun center => do
        drawPart p (center + ⟨-4, 0⟩) 14 ink paper
        if count > 1 then Draw.text s!"{count}" (center + ⟨16, 12⟩) 12 bloomed

def bagUi (g : Garden) (hand : Hand) (page : Nat) : Ui TendAct Unit :=
  let piles := g.piles
  let pages := max 1 ((piles.length + perPage - 1) / perPage)
  let page := page % pages
  let shown := (piles.drop (page * perPage)).take perPage
  column (gap := 4) do
    row (gap := 4) do for (p, count) in shown.take 16 do pile hand p count
    row (gap := 4) do
      for (p, count) in shown.drop 16 do pile hand p count
      if pages > 1 then button (.turnPage (page + 1)) do small s!"次 {page + 1}/{pages}" mist 90

def Phase.Tending.screen (t : Phase.Tending) (kept : Kept) : Pinned TendAct Unit := do
  let g := kept.garden
  pinned .topLeft (margin := 14) do
    column (gap := 8) do
      text "つぎき" 34 leaf
      text (if kept.best.steps = 0 then "はじめての庭" else s!"最長 {clockText kept.best.steps}  最多 {shortNumber kept.best.kills}体") 14 mist
  pinned .topRight (margin := 14) do
    shortcut .depart .depart do
      frame ⟨180, 50⟩ (fill := leaf) (edge := paper) (round := 12) do text "出かける Enter" 19 ink
  pinned .top (margin := 24) do treeUi g t.hand
  pinned .bottom (margin := 8) do
    column (gap := 7) do
      text s!"ぜんぶ咲くと  {(Canopy.full g.tree).arsenal.words}" 14 bloomed
      explain g t.hand
      bagUi g t.hand t.page

inductive RunAct | quit

def Phase.Running.screen (_r : Phase.Running) : Pinned RunAct Unit :=
  pinned .bottomLeft (margin := 10) do
    shortcut .quit .leave do small "切り上げる Esc" mist

inductive OverAct | goHome

def Phase.Over.screen (o : Phase.Over) (kept : Kept) : Ui OverAct Unit :=
  let b := o.battle
  let found := b.found.toList
  anywhere .goHome do
    column (gap := 24) do
      text "ランの終わり" 44 bloomed
      text s!"{clockText b.clock}   {shortNumber b.kills}体   咲いた花 {b.canopy.flowers}" 24 paper
      text (if b.clock ≥ kept.best.steps && b.clock > 0 then "これまでで一番長い" else s!"最長 {clockText kept.best.steps}") 16 leaf
      text (if found.isEmpty then "持ち帰った部品は無い" else "持ち帰った部品") 18 mist
      row (gap := 12) do
        for p in found.take 14 do picture ⟨40, 40⟩ fun center => drawPart p center 18 panel paper
        if found.length > 14 then text s!"ほか{found.length - 14}" 18 mist
      text "Enterか、クリックで庭へ帰る" 18 leaf
end Game
