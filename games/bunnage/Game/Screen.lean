import Game.World
import Game.Actions
import Game.Palette
namespace Game
open Igata Ui

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n
def clockText (steps : Nat) : String := s!"{steps / 3600}:{twoDigits (steps / 60 % 60)}"

def sign (width height : Float) (inner : Ui Empty Unit) : Ui Empty Unit :=
  frame ⟨width, height⟩ (fill := paper.fade 0.93) (edge := ink) (round := 22) inner

inductive TitleAct | start | repaint

def Phase.Title.screen (_t : Phase.Title) (best : Option Best) (theme : Theme) : Pinned TitleAct Unit := do
  pinned .center (margin := 0) do
    button .start (focused := true) do
      sign 600 330 do
        column (gap := 17) do
          text "ぶんなげ" 76 berry
          text "なんでも掴んで、ぶん投げろ！" 24 ink
          text "押し寄せる敵をなぎ倒すと強くなり、もっと重い物を掴める" 17 (ink.fade 0.8)
          text "歩く: 矢印、WASD、左の指でずらす" 16 (ink.fade 0.8)
          text "押すと掴み、離すと投げる: クリック、Space、右の指" 16 (ink.fade 0.8)
          text "掴んだまま二つ目を掴むと、技になる: 右クリック、X" 16 (ink.fade 0.8)
          if let some b := best then text s!"いちばん速い記録 {clockText b.steps}" 17 sky
          text "Enterか、この札をクリックではじめる" 19 berry
  pinned .topRight (margin := 12) do
    button .repaint do
      frame ⟨180, 36⟩ (fill := paper.fade 0.93) (edge := ink) (round := 12) do
        text s!"配色 {theme.label} {Shortcuts.key Action.Press.repaint}" 15 ink

inductive OverAct | leave

def Phase.Over.screen (o : Phase.Over) (best : Option Best) : Ui OverAct Unit :=
  anywhere .leave do
    sign 560 290 do
      column (gap := 20) do
        match o.verdict with
        | .won =>
          text "ドラゴンをぶん投げた！" 42 berry
          text (clockText o.battle.clock) 40 ink
          text s!"{o.battle.felled} 体撃破" 24 ink
          if best.any (·.steps = o.battle.clock) then text "いちばん速い！" 22 sky
        | .lost =>
          text "のびてしまった…" 42 berry
          text s!"レベル {o.battle.hero.level.val}　{o.battle.felled} 体撃破　{clockText o.battle.clock}" 24 ink
        text "Enterか、クリックでもどる" 18 (ink.fade 0.8)
end Game
