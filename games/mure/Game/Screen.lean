import Game.Effects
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

def Pick.left : Pick → Pick | .a => .a | .b => .a | .c => .b
def Pick.right : Pick → Pick | .a => .b | .b => .c | .c => .c

def card (pick : Pick) (u : Upgrade) (focused : Bool := false) : Ui Pick Unit :=
  button pick (pick.key :: if focused then [.confirm] else []) do
    frame ⟨210, 130⟩ (fill := if focused then 0x34466f else 0x24304f) (edge := if focused then gold else mint) (round := 14) do
      column (gap := 24) do
        text pick.number 22 (if focused then gold else mint)
        text u.label 22 paper

def Fold.flip : Fold → Fold | .closed => .opened | .opened => .closed

def unfold : Motion := Change.slide ⟨0, -12⟩ .zero ++ .fade 0 1 |>.over 10 .slowDown

def foldable (now : Fold) (since : Nat) (inner : Ui Empty Unit) : Ui Fold Unit :=
  column (gap := 14) do
    button now.flip [.up, .down] do
      frame ⟨210, 36⟩ (fill := ink) (edge := ice) (round := 8) do
        text (match now with | .closed => "くわしく ↑" | .opened => "閉じる ↑") 16 ice
    match now with
    | .closed => pure ()
    | .opened => moving unfold since .onceVisible (inner.map nofun)

def cards (c : Phase.Choosing) (shown : Nat) : Ui (Answer Pick Pick) Unit :=
  let focus := c.desk.focus
  onKey (.look focus.left) [.left] <| onKey (.look focus.right) [.right] do
    row (gap := 30) do
      for pick in (Listed.all : Array Pick) do
        (moving (cardIn.after pick.wait) shown .onceVisible do
          card pick (c.offers.get pick) (focused := pick == focus)).map .act

def Phase.Choosing.screen (c : Phase.Choosing) (fx : Effects) : Ui (Answer Desk Pick) Unit :=
  column (gap := 36) do
    text "強化をえらぶ" 34 gold
    (cards c fx.scene.steps).map fun
      | .look focus => .look { c.desk with focus }
      | .act pick => .act pick
    (foldable c.desk.detail fx.detail.steps do text (c.offers.get c.desk.focus).about 18 paper).map fun detail => .look { c.desk with detail }
end Game
