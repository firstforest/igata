import Game.World
import Game.Actions
namespace Game
open Igata Ui

variable [Tuning]

def ink : Color := 0x21332f
def paper : Color := 0xfaf6e9
def leaf : Color := 0x2f7d4f
def water : Color := 0x3d9ad1
def petal : Color := 0xf07ca3

def twoDigits (n : Nat) : String := if n < 10 then s!"0{n}" else toString n
def clockText (steps : Nat) : String := s!"{steps / 3600}:{twoDigits (steps / 60 % 60)}.{twoDigits (steps % 60 * 100 / 60)}"

def plate (label : String) (focused : Bool) (width : Float := 190) : Ui Empty Unit :=
  frame ⟨width, 64⟩ (fill := if focused then leaf else paper) (edge := if focused then ink else leaf) (round := 16) do
    text label 20 (if focused then paper else ink)

def CourseId.moved (id : CourseId) : Dir → CourseId
  | .left | .up => ⟨id.val - 1, by omega⟩
  | .right | .down => id.next?.getD id

def card (id : CourseId) (best : Option Best) (focused : Bool) : Ui CourseId Unit :=
  button id (focused := focused) do
    frame ⟨250, 190⟩ (fill := if focused then leaf else paper) (edge := if focused then ink else leaf) (round := 20) do
      let words := if focused then paper else ink
      column (gap := 14) do
        text s!"{id.val + 1}" 44 (if focused then 0xffe08a else leaf)
        text id.course.name 22 words
        match best with
        | some b =>
          text (clockText b.steps) 18 words
          text s!"しずく {b.drops} / {id.course.drops.length}" 16 words
        | none => text "まだ" 16 (words.fade 0.6)

def Phase.Choosing.screen (c : Phase.Choosing) (album : Album) : Ui (Answer CourseId CourseId) Unit :=
  column (gap := 26) do
    text "ぴょん" 64 leaf
    text "カエルを、池まで連れていく" 20 ink
    onMove (fun dir => .look (c.focus.moved dir)) do
      row (gap := 20) do
        for id in List.finRange courseCount do (card id (album.bestOf id) (id == c.focus)).map .act
    text "走る: 矢印、A D、左の指でずらす　　跳ぶ: Space、Z、右の指でさわる(長いほど高い)" 16 ink

inductive PlayAct | leave

def Phase.Playing.screen (p : Phase.Playing) : Ui PlayAct Unit :=
  let t := p.trip
  let readout (width : Float) (label : String) : Ui PlayAct Unit := picture ⟨width, 44⟩ fun center => do
    Draw.box center ⟨width, 36⟩ (paper.fade 0.85) 18
    Draw.text label center 17 ink
  column (gap := 0) do
    row (gap := 12) do
      readout 150 s!"しずく {t.gathered} / {t.course.course.drops.length}"
      readout 130 (clockText t.clock)
      picture ⟨486, 60⟩ fun _ => pure ()
      shortcut .leave .leave do
        frame ⟨130, 40⟩ (fill := paper.fade 0.85) (edge := leaf) (round := 18) do text "もどる Esc" 15 ink
    picture ⟨960, 470⟩ fun _ => pure ()

inductive ClearedAct | begin (course : CourseId) | leave

def Phase.Cleared.screen (c : Phase.Cleared) : Ui ClearedAct Unit :=
  let all := c.course.course.drops.length
  column (gap := 26) do
    text "池についた！" 54 leaf
    text (clockText c.score.steps) 40 ink
    text (if c.score.drops = all then s!"しずくを{all}こ、ぜんぶ集めた" else s!"しずく {c.score.drops} / {all}") 22 ink
    text (if c.score.faints = 0 then "一度も気絶しなかった" else s!"気絶 {c.score.faints}回") 18 ink
    row (gap := 18) do
      if let some next := c.course.next? then button (.begin next) (focused := true) do plate "次の道" true
      button (.begin c.course) do plate "もう一度" false
      shortcut .leave .leave (focused := c.course.next?.isNone) do plate "道をえらぶ" c.course.next?.isNone
end Game
