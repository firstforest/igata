import Game.Paint
namespace Game
open Igata Ui

variable [Tuning]

def panel : Color := 0x1c262c
def raisedPanel : Color := 0x2b3940

inductive TitleAct | start

def Phase.Title.screen (_t : Phase.Title) : Ui TitleAct Unit :=
  anywhere .start do
    column (gap := 26) do
      text "とりで" 68 gold
      text "働き手が鉱石を運び、兵を作り、相手のとりでを落とす" 20 paper
      picture ⟨10, 20⟩ fun _ => pure ()
      text "ドラッグで囲んで選び、行き先を押して命じる" 18 (paper.fade 0.75)
      text "地図を押すか、矢印で見る所を動かす" 18 (paper.fade 0.75)
      picture ⟨10, 20⟩ fun _ => pure ()
      text "Enterか、クリックではじめる" 20 leaf

def plate (width : Float) (label below : String) (bright : Bool) : Ui Empty Unit :=
  frame ⟨width, 76⟩ (fill := raisedPanel) (edge := if bright then leaf else stone) (round := 9) do
    column (gap := 9) do
      text label 17 (if bright then paper else paper.fade 0.45)
      text below 13 (if bright then gold else gold.fade 0.45)

def Kind.key : Kind → Action.Press | .worker => .trainWorker | .soldier .sword => .trainSword | .soldier .bow => .trainBow

def trainButton (gold : Nat) (kind : Kind) : Ui DeskAct Unit :=
  shortcut (.train kind) kind.key do plate 96 s!"{Shortcuts.key kind.key} {kind.label}" s!"{kind.price}" (kind.price ≤ gold)

def Manner.label : Manner → String | .fighting => "戦いながら" | .hurrying => "急いで"

def Forge.words : Forge → String × String
  | .cold _ => ("手すき", "")
  | .working w => (s!"{w.making.label}", if w.waiting.isEmpty then "" else s!"あと{w.waiting.length}")

def stock (army : @& Army names foes) : Ui DeskAct Unit :=
  let (making, waiting) := army.keep.forge.words
  frame ⟨128, 86⟩ (fill := panel) (edge := panel) (round := 0) do
    column (gap := 8) do
      text s!"{army.gold}" 30 gold
      text s!"駒 {army.units.size}/{mostUnits.nat}" 13 paper
      text s!"{making} {waiting}" 13 (paper.fade 0.75)

def Battle.screen (b : Battle) : Ui DeskAct Unit :=
  column (gap := 0) do
    picture ⟨960, 540 - deskHeight⟩ fun _ => pure ()
    frame ⟨960, deskHeight⟩ (fill := panel) (edge := stone) (round := 0) do
      row (gap := 9) do
        pad (fun p => .look (landSize * (0.5 : Float) + p * (1 / mapScale))) do picture mapSize (drawMap b)
        stock b.armies.mine
        for kind in [Kind.worker, .soldier .sword, .soldier .bow] do trainButton b.armies.mine.gold kind
        shortcut .everyone .everyone do plate 92 s!"{Shortcuts.key Action.Press.everyone} 兵ぜんぶ" "選ぶ" true
        shortcut .manner .manner do plate 122 s!"{Shortcuts.key Action.Press.manner} {b.desk.manner.label}" "進み方" true
        shortcut .letGo .letGo do plate 92 "はなす" s!"{b.chosen.size}" (!b.chosen.isEmpty)

inductive OverAct | leave

def Phase.Over.screen (o : Phase.Over) : Ui OverAct Unit :=
  let seconds := o.battle.clock / 60
  anywhere .leave do
    column (gap := 28) do
      match o.verdict with
      | .won => text "とりでを落とした" 54 gold
      | .lost => text "とりでが落ちた" 54 theirsColor
      text s!"{seconds / 60}分{seconds % 60}秒" 24 paper
      text "Enterか、クリックでもどる" 18 leaf
end Game
