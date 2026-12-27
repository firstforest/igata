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
  | .choosing c => some c.battle
  | .over o => some o.battle

def finite (v : Vec2) : Bool := v.x.isFinite && v.y.isFinite

def spots : Glow → Array Vec2
  | .bolt path => path
  | .wave center _ | .burst center | .mend center => #[center]

def positions (b : Battle) : Array Vec2 :=
  let p := b.props
  #[b.hero.pos] ++ b.foes.filterMap (some ·.pos) ++ p.shots.map (·.pos) ++ p.globs.map (·.pos) ++ p.spears.map (·.pos) ++ p.gems.map (·.pos)
    ++ p.pools.map (·.pos) ++ p.fuses.map (·.pos) ++ p.dying.map (·.pos) ++ p.pops.map (·.pos) ++ p.glows.flatMap (spots ·.glow)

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
      | .choosing _, some a, some b => expect b.clock = a.clock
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
  { rng := ⟨1⟩, phase := (Phase.Title.boot.begin.advance (.ongoing battle)).any }

def battle : Script World Cue Battle := do
  let some b := Phase.battle? (← world).phase | throw "戦いが始まっていない"
  return b

def choosing : Script World Cue (Option Phase.Choosing) :=
  return match (← world).phase with | .choosing c => some c | _ => none

def press (b : Button) : Input := { held := b.mask, fresh := b.mask, pointer := .zero }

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
      waitFor "傷つく" 5 fun _ cues => cues.contains .hurt
      let hurt := (← battle).hero.health.now.val
      wait 30
      expect (← battle).hero.health.now.val = hurt },
  { name := "近くの敵を撃って倒すと、石が残る"
    start := arena #[grunt ⟨120, 0⟩]
    script := do
      waitFor "倒す" 120 fun _ cues => cues.contains .kill
      let b ← battle
      expect b.kills = 1
      expect b.props.gems.size = 1 },
  { name := "毒吐きを倒すと、毒の沼が残る"
    start := arena #[.spawn ⟨100, 0⟩ (.spitter (.prowl .hatch)) 1]
    script := do
      waitFor "倒す" 120 fun _ cues => cues.contains .kill
      expect (← battle).props.pools.size = 1 },
  { name := "爆弾は、倒すと爆ぜて周りを燃やす"
    start := arena #[.spawn ⟨100, 0⟩ .bomb 1, grunt ⟨130, 0⟩ 100]
    script := do
      waitFor "爆ぜる" 120 fun _ cues => cues.contains .burst
      expect (← battle).foes.any (·.burning) },
  { name := "石を拾ってレベルが上がり、選ぶと戦いへ戻る"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.contains .levelUp
      expect (← battle).hero.level.val = 2
      wait 30
      hold [.one] 1
      expect (← choosing).isNone
      let clock := (← battle).clock
      wait 1
      expect (← battle).clock = clock + 1 },
  { name := "強化は、カードが見えるまで押せず、見えたら動いている間も押せる"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.contains .levelUp
      wait 5
      hold [.three] 1
      expect (← choosing).isSome
      wait 8
      hold [.three] 1
      expect (← choosing).isNone },
  { name := "選択中を動かして、決定で選ぶ"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.contains .levelUp
      wait 30
      hold [.right] 1
      wait 1
      hold [.right] 1
      expect (← choosing).any (·.desk.focus == .c)
      hold [.confirm] 1
      expect (← choosing).isNone },
  { name := "説明を開いても、選択中は変わらない"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.contains .levelUp
      wait 30
      hold [.right] 1
      hold [.up] 1
      expect (← choosing).any fun c => c.desk.focus == .b && c.desk.detail matches .opened },
  { name := "選択中でも、カードが見えるまで決定で選べない"
    start := arena (gems := #[{ pos := .zero, worth := 8 }])
    script := do
      waitFor "レベルが上がる" 2 fun _ cues => cues.contains .levelUp
      hold [.right] 1
      hold [.confirm] 1
      expect (← choosing).isSome },
  { name := "止まってから押せる形では、動いている間は押せない"
    start := arena
    script := do
      let button : Ui Pick Unit := Ui.moving (Change.fade 0 1 |>.over 10 |>.after 5) 14 .onceSettled (card .a .more)
      expect (button.pressed (press .one)).isNone
      let button : Ui Pick Unit := Ui.moving (Change.fade 0 1 |>.over 10 |>.after 5) 15 .onceSettled (card .a .more)
      expect (button.pressed (press .one)).isSome },
  { name := "体力が尽きると負け、決定で題名へ戻る"
    start := arena #[grunt ⟨10, 0⟩ 1000]
    script := do
      waitFor "負ける" 1200 fun _ cues => cues.contains .dead
      hold [.confirm] 1
      expect (Phase.battle? (← world).phase).isNone }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
