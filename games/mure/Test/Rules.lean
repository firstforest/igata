import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def Phase.battle? : Phase → Option Battle
  | .title _ => none
  | .playing p => some p.battle
  | .dealing d => some d.battle
  | .choosing c => some c.battle
  | .over o => some o.battle

def finite (v : Vec2) : Bool := v.x.isFinite && v.y.isFinite

def positions (b : Battle) : Array Vec2 :=
  let p := b.props
  #[b.hero.pos] ++ b.foes.filterMap (some ·.pos) ++ p.shots.map (·.pos) ++ p.globs.map (·.pos) ++ p.spears.map (·.pos) ++ p.gems.map (·.pos)
    ++ p.pools.map (·.pos) ++ p.fuses.map (·.pos)

def laws : Array Law := #[
  { name := "位置は、いつも数のまま"
    holds _ after _ := do
      if let some b := Phase.battle? after.phase then
        let lost := (positions b).filter (!finite ·)
        expect lost.size = 0 },
  { name := "敵の通し番号は、重ならない"
    holds _ after _ := do
      if let some b := Phase.battle? after.phase then
        for (a, next) in b.names.zip (b.names.extract 1 b.names.size) do expect a < next
        if let some last := b.names.back? then expect last < b.nextName },
  { name := "時計は、戦いの間だけ1ずつ進む"
    holds before after _ := do
      match before.phase, Phase.battle? before.phase, Phase.battle? after.phase with
      | .playing _, some a, some b => expect b.clock = a.clock + 1
      | .dealing _, some a, some b | .choosing _, some a, some b => expect b.clock = a.clock
      | _, _, _ => return },
  { name := "敵は、倒した時だけ減る"
    holds before after _ := do
      if let (.playing p, some b) := (before.phase, Phase.battle? after.phase) then
        let a := p.battle
        expect b.foes.size + b.kills = a.foes.size + a.kills + (b.nextName - a.nextName) }]

def arena (foes : Array Enemy.Alive := #[]) (hero : Hero := .fresh) (pools : Array Pool := #[]) (gems : Array Gem := #[]) : World :=
  let battle : Battle := {
    clock := 0, hero, names := .range foes.size, foes := .numbered foes, props := { pools, gems }
    nextName := foes.size, cooldown := 30, kills := 0 }
  { rng := ⟨1⟩, phase := (Phase.Title.boot.begin.advance (.ongoing battle)).any, effects := {} }

def battle : Script World Cue Battle := do
  let some b := Phase.battle? (← world).phase | throw "戦いが始まっていない"
  return b

def choosing : Script World Cue (Option Phase.Choosing) :=
  return match (← world).phase with | .choosing c => some c | _ => none

def press (k : Key) : Input := { held := Input.mask k, fresh := Input.mask k, pointer := .zero }

def grunt (pos : Vec2) (hp : Pos := 4) : Enemy.Alive := .spawn pos .grunt hp

def scenarios : Array Scenario := #[
  { name := "毒の沼に入ると、主人公の体力が減る"
    start := arena (pools := #[{ pos := .zero, left := 300 }])
    script := do
      wait 60
      let b ← battle
      expect b.hero.poisoned
      expect b.hero.health.now.val < 12 },
  { name := "毒の沼の外では、体力が減らない"
    start := arena (pools := #[{ pos := ⟨200, 0⟩, left := 300 }])
    script := do
      wait 60
      expect (← battle).hero.health.now.val = 12 },
  { name := "体当たりの後は、しばらく続けて傷つかない"
    start := arena #[grunt ⟨10, 0⟩ 100]
    script := do
      waitFor "傷つく" 5 fun _ cues => cues.any (· matches .hurt)
      let hurt := (← battle).hero.health.now.val
      wait 30
      expect (← battle).hero.health.now.val = hurt },
  { name := "近くの敵を撃って倒すと、石が残る"
    start := arena #[grunt ⟨120, 0⟩]
    script := do
      waitFor "倒す" 120 fun _ cues => cues.any (· matches .kill _)
      let b ← battle
      expect b.kills = 1
      expect b.props.gems.size = 1 },
  { name := "毒吐きを倒すと、毒の沼が残る"
    start := arena #[.spawn ⟨100, 0⟩ (.spitter (.prowl .hatch)) 1]
    script := do
      waitFor "倒す" 120 fun _ cues => cues.any (· matches .kill _)
      expect (← battle).props.pools.size = 1 },
  { name := "爆弾は、倒すと爆ぜて周りを燃やす"
    start := arena #[.spawn ⟨100, 0⟩ .bomb 1, grunt ⟨130, 0⟩ 100]
    script := do
      waitFor "爆ぜる" 120 fun _ cues => cues.any (· matches .burst _)
      expect (← battle).foes.any (·.burning) },
  { name := "石を拾ってレベルが上がり、選ぶと戦いへ戻る"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      expect (← battle).hero.level.val = 2
      wait 30
      hold [.one] 1
      expect (← choosing).isNone
      let clock := (← battle).clock
      wait 1
      expect (← battle).clock = clock + 1 },
  { name := "札を配り終えるまで選べず、終わるとどの札もすぐ選べる"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 24
      hold [.one, .two, .three, .decide] 1
      expect (← world).phase matches .dealing _
      wait 1
      hold [.three] 1
      expect (← world).phase matches .playing _ },
  { name := "選択中を動かして、決定で選ぶ"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 30
      hold [.right] 1
      wait 1
      hold [.right] 1
      expect (← choosing).any (·.view.focus == .c)
      hold [.decide] 1
      expect (← choosing).isNone },
  { name := "説明を開いても、選択中は変わらない"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 30
      hold [.right] 1
      hold [.up] 1
      expect (← choosing).any fun c => c.view.focus == .b && c.view.detail matches .opened },
  { name := "選択中の札は、ポインタがどこにあってもSpaceで選べる"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 30
      hold [.right] 1
      wait 1
      hold [.right] 1
      let some c ← choosing | throw "選ぶ画面にいない"
      expect c.screen.pressed (press .decide) matches some (.act .c) },
  { name := "矢印と決定を同時に押すと、選ばずに選択中だけが動く"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 30
      hold [.right, .decide] 1
      expect (← choosing).any (·.view.focus == .b) },
  { name := "説明を開け閉めするボタンは、押しても同じ場所にある"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.any (· matches .levelUp)
      wait 30
      let click : Input := { held := Input.touch, fresh := Input.touch, pointer := ⟨480, 388⟩ }
      let some c ← choosing | throw "選ぶ画面にいない"
      expect c.screen.pressed click matches some (.look { detail := .opened, .. })
      hold [.up] 1
      let some c ← choosing | throw "選ぶ画面にいない"
      expect c.screen.pressed click matches some (.look { detail := .closed, .. }) },
  { name := "体力が尽きると負け、決定で題名へ戻る"
    start := arena #[grunt ⟨10, 0⟩ 1000]
    script := do
      waitFor "負ける" 1200 fun _ cues => cues.any (· matches .dead)
      hold [.decide] 1
      expect (Phase.battle? (← world).phase).isNone }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
