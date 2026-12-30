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

def twigLine (center stem : Vec2) (color : Color) (flows : List Influence := []) : Draw Unit :=
  let dir := stem.unit
  let start := center + stem - dir * (19 : Float)
  let stop := center + dir * (19 : Float)
  if flows.isEmpty then Draw.freehand do Draw.segment start stop 3 color else drawFlow start stop 3 flows

def drawTimes (sap : Sap) (center : Vec2) : Draw Unit := do
  if sap.times > 1 then
    Draw.freehand do Draw.box center ⟨22, 15⟩ bloomed 7
    Draw.text s!"×{sap.times}" center 12 ink

/-- 見ている部品と、この場所の部品の関わり -/
def tiesTo (t : Tree) (regarded spot : Spot) : List Influence := t.influences regarded spot ++ t.influences spot regarded

def cell (g : Garden) (hand : Hand) (width : Float) (spot : Spot) : Ui TendAct Unit :=
  let size : Vec2 := ⟨width, rowHeight⟩
  let stem := spot.stem width
  let sap := g.tree.sapAt spot
  match g.tree.at spot, hand with
  | .absent, _ => picture size fun _ => pure ()
  | .bud, .holding part =>
    button (.graft spot part) do
      picture size fun center => do
        twigLine center stem (leaf.fade 0.7) (sap.flows part)
        Draw.freehand do
          Draw.circle center 13 ground
          Draw.circle center 13 leaf 2.5
        Draw.text "+" center 18 leaf
        drawTimes sap (center + ⟨5, -20⟩)
  | .bud, _ => picture size fun center => do
      twigLine center stem (bark.fade 0.3)
      Draw.freehand do Draw.circle center 5 (leaf.fade 0.6)
  | .grafted p, _ =>
    let act : TendAct := match hand with
      | .holding part => .graft spot part
      | .regarding old => .reach (if old = spot then .empty else .regarding spot)
      | .empty => .reach (.regarding spot)
    let ties := match hand with | .regarding r => tiesTo g.tree r spot | _ => []
    let aside := match hand with | .regarding r => r ≠ spot && ties.isEmpty | _ => false
    button act do
      picture size fun center => do
        twigLine center stem bark (sap.flows p)
        Draw.freehand do
          if hand = .regarding spot then Draw.circle center 22 paper
          for (tie, inner) in ties.zipIdx do Draw.circle center (24 - 4 * inner.toFloat) tie.color 3.5
        drawPart p center 17 panel p.skill.color
        if p.skill = .mimic then
          Draw.freehand do Draw.circle (center + ⟨14, 13⟩) 9 echo
          Draw.text (sap.skill p).emblem (center + ⟨14, 13⟩) 12 paper
        drawTimes sap (center + ⟨5, -20⟩)
        if aside then Draw.freehand do Draw.circle center 25 (ground.fade 0.65)

def treeUi (g : Garden) (hand : Hand) : Ui TendAct Unit :=
  column (gap := 0) do
    picture ⟨treeWidth, rootHeight⟩ fun center => do
      Draw.freehand do Draw.circle center 14 bark
      Draw.text "根" center 14 paper
    for depth in [0, 1, 2, 3] do
      let spots := Spot.row depth
      row (gap := 0) do
        for spot in spots do cell g hand (treeWidth / spots.length.fastFloat) spot

def small (label : String) (color : Color) (width : Float := 150) : Ui Empty Unit :=
  frame ⟨width, 32⟩ (fill := panel) (edge := color) (round := 8) do text label 15 color

def Sap.xpText (s : Sap) : String := s!"経験値{(s.thirst.val + 1) / 2}"

def needText (sap : Sap) (p : Part) : String :=
  match p.need with
  | none => s!"解放: {sap.xpText}"
  | some e => s!"解放: {sap.xpText} と、{e.about (sap.goal e).val}"

def influenceText (sap : Sap) (p : Part) : String :=
  let gifts := (if p.skill = .mimic then [s!"上の「{sap.above.label}」を写している"] else [])
    ++ (if sap.times > 1 then [s!"倍化で効果が{sap.times}倍"] else []) ++ (if sap.hurry > 0 then [s!"促しで条件が{sap.hurry + 1}分の1"] else [])
  "、".intercalate gifts

def explain (g : Garden) (hand : Hand) : Ui TendAct Unit :=
  frame ⟨900, 74⟩ (fill := ink) (edge := rim) (round := 10) do
    match hand with
    | .empty => guide
    | .holding p =>
      column (gap := 7) do
        text s!"{p.skill.label}: {p.skill.about}" 17 p.skill.color
        text (needText .root p ++ "(いちばん上の段。下の段ほど重い)") 14 mist
    | .regarding spot =>
      match g.tree.at spot with
      | .absent | .bud => guide
      | .grafted p =>
        let sap := g.tree.sapAt spot
        let gifts := influenceText sap p
        row (gap := 20) do
          column (gap := 6) do
            text s!"{p.skill.label}: {p.skill.about}" 17 p.skill.color
            text (needText sap p) 14 mist
            unless gifts.isEmpty do text gifts 14 bloomed
          button (.uproot spot) do small "先の枝ごと抜く" fruitRed
where
  guide : Ui TendAct Unit :=
    column (gap := 8) do
      text "下の部品を選んで、木の芽を押すと継げる。木の部品を押すと、関わりが見える" 15 mist
      row (gap := 26) do
        text "倍 すぐ下を2倍" 14 Influence.doubles.color
        text "写 すぐ上と同じ" 14 Influence.copied.color
        text "促 下すべての条件を軽く" 14 Influence.hurries.color

def perPage : Nat := 32

def pile (hand : Hand) (p : Part) (count : Nat) : Ui TendAct Unit :=
  let held := hand = .holding p
  button (.reach (if held then .empty else .holding p)) do
    frame ⟨48, 44⟩ (fill := if held then lit else panel) (edge := if held then bloomed else panel) (round := 8) do
      picture ⟨44, 40⟩ fun center => do
        drawPart p (center + ⟨-2, 2⟩) 14 ink p.skill.color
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

def lootCard (p : Part) (count : Nat) : Ui Empty Unit :=
  frame ⟨294, 46⟩ (fill := panel) (edge := rimOf p.need) (round := 8) do
    row (gap := 8) do
      picture ⟨36, 40⟩ fun center => drawPart p (center + ⟨2, 2⟩) 14 ink p.skill.color
      column (gap := 5) do
        text (p.skill.label ++ (if count > 1 then s!" ×{count}" else "")) 15 p.skill.color
        text p.skill.about 11 mist

def Phase.Over.screen (o : Phase.Over) (kept : Kept) : Ui OverAct Unit :=
  let b := o.battle
  let piles := pilesOf b.found.toList
  let record := if b.clock ≥ kept.best.steps && b.clock > 0 then "これまでで一番長い" else s!"最長 {clockText kept.best.steps}"
  anywhere .goHome do
    column (gap := 14) do
      text s!"{clockText b.clock}   {shortNumber b.kills}体   咲いた花 {b.canopy.flowers}" 26 bloomed
      text record 15 leaf
      text (if piles.isEmpty then "手に入れたスキルは無い" else s!"手に入れたスキル {b.found.size}") 20 paper
      column (gap := 6) do
        for line in List.range 6 do
          let cards := (piles.drop (line * 3)).take 3
          unless cards.isEmpty do row (gap := 8) do for (p, count) in cards do lootCard p count
      if piles.length > 18 then text s!"ほか{piles.length - 18}種類" 14 mist
      text "Enterか、クリックで庭へ帰る" 16 leaf
end Game
