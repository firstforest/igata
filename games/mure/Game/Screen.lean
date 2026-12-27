import Game.Phase
import Game.Actions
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
  anywhere .start do
    column (gap := 148) do
      text "むれ" 64 paper
      text "Enterか、クリックではじめる" 20 gold

def Pick.shortcut : Pick → Action.Press | .a => .pickLeft | .b => .pickMiddle | .c => .pickRight
def Pick.wait (steps : Nat) : Pick → Nat | .a => 0 | .b => steps * 3 / 13 | .c => steps * 6 / 13

def dim : Motion := Change.fade 0 1 |>.over 10
def cardIn (steps : Nat) (pick : Pick) : Motion := Change.slide ⟨0, 60⟩ .zero ++ .grow 0.8 1 ++ .fade 0 1 |>.over (steps - Pick.wait steps .c) .slowDown |>.after (pick.wait steps)


def card (pick : Pick) (u : Upgrade) (focused : Bool := false) : Ui Pick Unit :=
  Ui.shortcut pick pick.shortcut (focused := focused) do
    frame ⟨210, 130⟩ (fill := if focused then 0x34466f else 0x24304f) (edge := if focused then gold else mint) (round := 14) do
      column (gap := 24) do
        text (Shortcuts.key pick.shortcut) 22 (if focused then gold else mint)
        text u.label 22 paper

def Fold.flip : Fold → Fold | .closed => .opened | .opened => .closed

def unfold : Motion := Change.slide ⟨0, -12⟩ .zero ++ .fade 0 1 |>.over 10 .slowDown

def foldable (now : Fold) (opening : Pose) (inner : Ui Empty Unit) : Ui Fold Unit :=
  column (gap := 14) do
    button now.flip do
      frame ⟨210, 36⟩ (fill := ink) (edge := ice) (round := 8) do
        text (match now with | .closed => "くわしく ↑" | .opened => "閉じる ↑") 16 ice
    posed (match now with | .closed => .unseen | .opened => opening) inner

def ViewState.moved (view : ViewState) : Dir → ViewState
  | .left => { view with focus := match view.focus with | .a | .b => .a | .c => .b }
  | .right => { view with focus := match view.focus with | .a => .b | .b | .c => .c }
  | .up | .down => { view with detail := view.detail.flip }

def board (offers : Offers) (view : ViewState) (opening : Pose) (deal : Pick → Ui Pick Unit → Ui Pick Unit) : Ui (Answer ViewState Pick) Unit :=
  onMove (fun dir => .look (view.moved dir)) do
    column (gap := 36) do
      text "強化をえらぶ" 34 gold
      row (gap := 30) do
        for pick in (Listed.all : Array Pick) do
          (deal pick (card pick (offers.get pick) (focused := pick == view.focus))).map .act
      (foldable view.detail opening do text (offers.get view.focus).about 18 paper).map fun detail => .look { view with detail }

def Phase.Dealing.screen (d : Phase.Dealing) : Ui Empty Unit :=
  posed .still do board d.offers .fresh .still fun pick => posed ((cardIn d.steps.val pick).pose d.age.val)

def Phase.Choosing.screen (c : Phase.Choosing) (opening : Pose := .still) : Ui (Answer ViewState Pick) Unit :=
  board c.offers c.view opening fun _ card => card

inductive OverAct | retry

def Phase.Over.screen (o : Phase.Over) : Ui OverAct Unit :=
  anywhere .retry do
    column (gap := 30) do
      text "ちからつきた" 48 rose
      text s!"たおした数 {o.battle.kills}" 24 paper
      text "Enterか、クリックでもどる" 18 gold
end Game
