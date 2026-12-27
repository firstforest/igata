import Game.World
import Game.Actions
namespace Game
open Igata Ui

variable [Tuning]

def ink : Color := 0x3b2a2a
def paper : Color := 0xfffaf0
def sun : Color := 0xffd24a
def berry : Color := 0xe4536a
def sky : Color := 0x4aa3df

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n
def clockText (steps : Nat) : String := s!"{steps / 3600}:{twoDigits (steps / 60 % 60)}"

def sign (width height : Float) (inner : Ui Empty Unit) : Ui Empty Unit :=
  frame ⟨width, height⟩ (fill := paper.fade 0.93) (edge := ink) (round := 22) inner

inductive TitleAct | start

def Phase.Title.screen (_t : Phase.Title) (best : Option Best) : Ui TitleAct Unit :=
  anywhere .start do
    column (gap := 16) do
      sign 600 330 do
        column (gap := 17) do
          text "ぶんなげ" 76 berry
          text "なんでも掴んで、ぶん投げろ！" 24 ink
          text "投げて倒すと強くなり、もっと重い物を掴める" 17 (ink.fade 0.8)
          text "歩く: 矢印、WASD、左の指でずらす" 16 (ink.fade 0.8)
          text "掴む、投げる: クリック、Space、右の指でさわる" 16 (ink.fade 0.8)
          if let some b := best then text s!"いちばん速い記録 {clockText b.steps}" 17 sky
          text "Enterか、クリックではじめる" 19 berry

inductive OverAct | leave

def Phase.Over.screen (o : Phase.Over) (best : Option Best) : Ui OverAct Unit :=
  anywhere .leave do
    sign 560 260 do
      column (gap := 20) do
        match o.verdict with
        | .won =>
          text "ドラゴンをぶん投げた！" 42 berry
          text (clockText o.battle.clock) 40 ink
          if best.any (·.steps = o.battle.clock) then text "いちばん速い！" 22 sky
        | .lost =>
          text "のびてしまった…" 42 berry
          text s!"レベル {o.battle.hero.level.val}　{clockText o.battle.clock}" 24 ink
        text "Enterか、クリックでもどる" 18 (ink.fade 0.8)
end Game
