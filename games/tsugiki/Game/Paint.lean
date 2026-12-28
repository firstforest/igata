import Game.World
import Game.Palette
namespace Game
open Igata Draw

variable [Tuning]

def Extra.color : Extra → Color
  | .kills => blood | .unhurt => shell | .fruit => fruitRed | .still => calm

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n
def clockText (steps : Nat) : String := s!"{steps / 3600}:{twoDigits (steps / 60 % 60)}"
def shortNumber (n : Nat) : String :=
  if n < 10000 then toString n
  else if n < 100000000 then s!"{n / 10000}.{n % 10000 / 1000}万"
  else if n < 1000000000000 then s!"{n / 100000000}.{n % 100000000 / 10000000}億"
  else s!"{n / 1000000000000}兆"

def Influence.color : Influence → Color
  | .doubles => bloomed | .copied => echo | .hurries => quick

def Skill.color : Skill → Color
  | .double => Influence.doubles.color | .mimic => Influence.copied.color | .hurry => Influence.hurries.color | _ => paper

def rimOf (need : Option Extra) : Color := match need with | none => rim | some e => e.color

/-- 部品の印。中が効果、色の付いたふちと小さな字が、付いた条件 -/
def drawPart (p : Part) (center : Vec2) (r : Float) (fill words : Color) : Draw Unit := do
  circle center r fill
  circle center r (rimOf p.need) (r / 7)
  text p.skill.emblem center (r * 1.05) words
  if let some e := p.need then
    let corner := center + ⟨-0.8 * r, -0.8 * r⟩
    circle corner (r * 0.5) e.color
    text e.emblem corner (r * 0.65) ink

/-- 中身を明かさない部品 -/
def drawSecret (center : Vec2) (r : Float) : Draw Unit := do
  circle center r panel
  circle center r bloomed (r / 7)
  text "？" center (r * 1.2) bloomed

/-- いま枝を流れている影響 -/
def Sap.flows (s : Sap) (p : Part) : List Influence :=
  (if s.times > 1 then [.doubles] else []) ++ (if p.skill = .mimic then [.copied] else []) ++ (if s.hurry > 0 then [.hurries] else [])

/-- 上の部品から下の部品へ、影響の色で流れを描く -/
def drawFlow (stem at_ : Vec2) (width : Float) (flows : List Influence) : Draw Unit := do
  let dir := (at_ - stem).unit
  let across : Vec2 := ⟨-dir.y, dir.x⟩
  let step := width + 1
  let start := -step * (flows.length.fastFloat - 1) / 2
  for (tie, i) in flows.zipIdx do
    let shift := across * (start + step * i.fastFloat)
    segment (stem + shift) (at_ + shift) width tie.color
    polygon 3 (Vec2.mix stem at_ 0.55 + shift) (width * 2) tie.color dir.angle

def filled (goal left : Pos) : Float := (goal.val - left.val).fastFloat / goal.val.fastFloat

/-- 経験値がたまるほど中が広がり、付いた条件が進むほどふちが濃くなる -/
def drawWaiting (p : Part) (sap : Sap) (lack : Lack p.need) (center : Vec2) (r : Float) : Draw Unit := do
  let (xp, extra) := progress sap lack
  circle center r panel
  circle center (r * xp) (dew.fade 0.6)
  circle center r ((rimOf p.need).fade (0.3 + 0.7 * extra)) 2
  text p.skill.emblem center (r * 1.05) paper
where
  progress (sap : Sap) : {need : Option Extra} → Lack need → Float × Float
    | _, .xp left => (filled sap.thirst left, 1)
    | some e, .extra left => (1, filled (sap.goal e) left)
    | some e, .both xp extra => (filled sap.thirst xp, filled (sap.goal e) extra)

/-- 横に寝かせた枝。`span` は、この枝が使う縦の幅 -/
def drawDormant (at_ stem : Vec2) (span : Float) : Twig n → Draw Unit
  | .tip | .bud => pure ()
  | .graft p l r => do
    segment stem at_ 1.5 (bark.fade 0.35)
    drawDormant (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawDormant (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    circle at_ 7 panel
    circle at_ 7 ((rimOf p.need).fade 0.6) 1
    text p.skill.emblem at_ 8 (paper.fade 0.45)

def drawSprig (sap : Sap) (at_ stem : Vec2) (span : Float) : Sprig n → Draw Unit
  | .bare => pure ()
  | .waiting p lack (l, r) => do
    segment stem at_ 2 bark
    drawDormant (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawDormant (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    drawFlow stem at_ 1.5 (sap.flows p)
    drawWaiting p sap lack at_ 10
  | .bloomed p l r => do
    segment stem at_ 3 paper
    drawFlow stem at_ 2 (sap.flows p)
    drawSprig (sap.below p) (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawSprig (sap.below p) (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    circle at_ 10 bloomed
    text p.skill.emblem at_ 10.5 ink
    if sap.times > 1 then text s!"×{sap.times}" (at_ + ⟨0, -15⟩) 10 bloomed

def canopyEdge : Float := 804

def drawCanopy (c : Canopy) : Draw Unit := do
  rect ⟨canopyEdge, 0⟩ ⟨screenW - canopyEdge, screenH⟩ (ink.fade 0.55)
  let root : Vec2 := ⟨820, 270⟩
  let span := 170
  drawSprig .root (root + ⟨26, -span⟩) root span c.left
  drawSprig .root (root + ⟨26, 0⟩) root span c.middle
  drawSprig .root (root + ⟨26, span⟩) root span c.right
  circle root 8 leaf

def Arsenal.words (a : Arsenal) : String :=
  let some_ (n : Nat) (s : String) : List String := if n = 0 then [] else [s!"{s}{n}"]
  "  ".intercalate <| [s!"威力{shortNumber a.might}", s!"弾{a.shot}"] ++ some_ a.haste "連射+" ++ some_ a.pierce "貫通+" ++ some_ a.blade "刃"
    ++ some_ a.thunder "雷" ++ some_ a.wave "波" ++ some_ a.burst "爆" ++ some_ (5 * a.vigor) "体力+" ++ some_ a.harvest "実り+"
end Game
