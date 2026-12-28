import Game.World
import Game.Palette
namespace Game
open Igata Draw

variable [Tuning]

def Need.color : Need → Color
  | .xp => dew | .kills => blood | .unhurt => shell | .fruit => fruitRed | .still => calm

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n
def clockText (steps : Nat) : String := s!"{steps / 3600}:{twoDigits (steps / 60 % 60)}"
def shortNumber (n : Nat) : String :=
  if n < 10000 then toString n
  else if n < 100000000 then s!"{n / 10000}.{n % 10000 / 1000}万"
  else if n < 1000000000000 then s!"{n / 100000000}.{n % 100000000 / 10000000}億"
  else s!"{n / 1000000000000}兆"

/-- 部品の印。中が効果、ふちが解放条件 -/
def drawPart (p : Part) (center : Vec2) (r : Float) (fill words : Color) : Draw Unit := do
  circle center r fill
  circle center r p.need.color (r / 6)
  text p.skill.emblem center (r * 1.05) words

/-- 満ちるほど、下から色が上がる -/
def drawWaiting (p : Part) (sap : Sap) (left : Pos) (center : Vec2) (r : Float) : Draw Unit := do
  let goal := (sap.goal p.need).val
  let filled := (goal - left.val).fastFloat / goal.fastFloat
  circle center r panel
  circle center (r * filled) (p.need.color.fade 0.6)
  circle center r p.need.color 1.5
  text p.skill.emblem center (r * 1.05) paper

/-- 横に寝かせた枝。`span` は、この枝が使う縦の幅 -/
def drawDormant (at_ stem : Vec2) (span : Float) : Twig n → Draw Unit
  | .tip | .bud => pure ()
  | .graft p l r => do
    segment stem at_ 1.5 (bark.fade 0.35)
    drawDormant (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawDormant (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    circle at_ 7 panel
    circle at_ 7 (p.need.color.fade 0.4) 1
    text p.skill.emblem at_ 8 (paper.fade 0.45)

def drawSprig (sap : Sap) (at_ stem : Vec2) (span : Float) : Sprig n → Draw Unit
  | .bare => pure ()
  | .waiting p left (l, r) => do
    segment stem at_ 2 bark
    drawDormant (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawDormant (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    drawWaiting p sap left at_ 10
  | .bloomed p l r => do
    segment stem at_ 3 bloomed
    drawSprig (sap.below p) (at_ + ⟨32, -span / 4⟩) at_ (span / 2) l
    drawSprig (sap.below p) (at_ + ⟨32, span / 4⟩) at_ (span / 2) r
    drawPart p at_ 10 bloomed ink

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
