import Game.Phase
namespace Game
open Igata Ui

variable [Tuning]

def ink : Color := 0x0d1321
def gold : Color := 0xffd166
def mint : Color := 0x5eead4
def rose : Color := 0xff6b81
def ice : Color := 0x9bdcff
def toxic : Color := 0x9be564
def paper : Color := 0xf4f1e8

inductive TitleAct | start

def Phase.Title.screen (_t : Phase.Title) : Ui TitleAct Unit :=
  button .start [.confirm, .fire] do
    column (gap := 148) do
      text "むれ" 64 paper
      text "Enterか、クリックではじめる" 20 gold

def Pick.key : Pick → Button | .a => .one | .b => .two | .c => .three
def Pick.number : Pick → String | .a => "1" | .b => "2" | .c => "3"
def Pick.wait : Pick → Nat | .a => 0 | .b => 6 | .c => 12

def dim : Motion := Change.fade 0 1 |>.over 10
def cardIn : Motion := Change.slide ⟨0, 60⟩ .zero ++ .grow 0.8 1 ++ .fade 0 1 |>.over cardSteps.nat .slowDown

def card (pick : Pick) (u : Upgrade) : Ui Pick Unit :=
  button pick [pick.key] do
    frame ⟨210, 130⟩ (fill := 0x24304f) (edge := mint) (round := 14) do
      column (gap := 24) do
        text pick.number 22 mint
        text u.label 22 paper

def Phase.Choosing.screen (c : Phase.Choosing) (shown : Nat) : Ui Pick Unit :=
  column (gap := 48) do
    text "強化をえらぶ" 34 gold
    row (gap := 30) do
      for pick in (Listed.all : Array Pick) do
        moving (cardIn.after pick.wait) shown .onceVisible do card pick (c.offers.get pick)
end Game
