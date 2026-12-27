import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def fallenOf (side : Side) (cues : Array Cue) : Nat := ((cues.flatMap Cue.died).filter (·.side = side)).size

def between (before after : World) (check : Battle → Battle → Except String Unit) : Except String Unit :=
  match before.phase, after.phase.battle? with
  | .playing p, some b => check p.battle b
  | _, _ => return

def laws : Array Law := #[
  { name := "駒は、倒れた時だけ減る"
    holds before after cues := between before after fun a b => do
      for side in [Side.mine, .theirs] do
        let born := ((b.names.get side).filter (· ≥ a.nextName)).size
        expect (b.armies.get side).units.size + fallenOf side cues = (a.armies.get side).units.size + born },
  { name := "駒は、岩に入らない"
    holds before after _ := between before after fun _ b => do
      for side in [Side.mine, .theirs] do
        for t in (b.armies.get side).units do expect (Tile.under t.pos).isOpen },
  { name := "たくわえは、作り始めた時だけ減る"
    holds before after cues := between before after fun a b => do
      expect b.armies.mine.gold ≥ a.armies.mine.gold || cues.any (· matches .queued) },
  { name := "同じ駒を2重に選ばない"
    holds before after _ := between before after fun _ b => do
      let chosen := b.chosen.map (·.name)
      expect chosen.toList.eraseDups.length = chosen.size }]

def soldier (arms : Arms) (pos : Vec2) : Troop := .raised (.soldier arms) pos { side := .mine, number := 0 }
def worker (pos : Vec2) (ore : OreId) : Troop := .raised .worker pos ore

def army (units : Array Troop) (gold : Nat) (health : Pos) : Army (.range units.size) :=
  { units := .numbered units, gold, keep := { health := .full health, reload := none, forge := .cold .build } }

def field (mine theirs : Array Troop := #[]) (gold : Nat := 0) (theirKeep : Pos := 700) : World :=
  let fresh := Battle.fresh
  let battle : Battle := {
    clock := 0, names := ⟨.range mine.size, .range theirs.size⟩, armies := ⟨army mine gold 700, army theirs 0 theirKeep⟩
    shots := ⟨#[], #[]⟩, chosen := #[], desk := fresh.desk, rival := fresh.rival, nextName := max mine.size theirs.size }
  { rng := ⟨1⟩, phase := .playing (Phase.Title.boot.begin battle), effects := {} }

def battle : Script World Cue Battle := do
  let some b := (← world).phase.battle? | throw "戦いが始まっていない"
  return b

def onScreen (place : Vec2) : Script World Cue OnScreen := return (← battle).camera.toScreen place

def home : Vec2 := keepPlace .mine
def beforeHome (x y : Float) : Vec2 := home + ⟨x, y⟩

def scenarios : Array Scenario := #[
  { name := "どの草地からも、どの鉱石ととりでへも道がある"
    start := field
    script := do
      for way in roadHome .mine :: roadHome .theirs :: OreId.all.map OreId.road do
        for t in Tile.all do if t.isOpen then expect way.connects t },
  { name := "働き手は、鉱石を掘ってたくわえを増やし続ける"
    start := field #[worker (beforeHome 60 0) { side := .mine, number := 0 }]
    script := do
      waitFor "納める" 900 fun _ cues => cues.any (· matches .income)
      let gold := (← battle).armies.mine.gold
      waitFor "また納める" 900 fun _ cues => cues.any (· matches .income)
      expect (← battle).armies.mine.gold = gold + gold },
  { name := "たくわえを払って作ると、駒が出てくる"
    start := field (gold := 60)
    script := do
      hold [.trainSword] 1
      expect (← battle).armies.mine.gold = 0
      waitFor "できる" 400 fun _ cues => cues.any (· matches .born)
      expect (← battle).armies.mine.units.size = 1 },
  { name := "たくわえが足りないと、作れない"
    start := field (gold := 59)
    script := do
      hold [.trainSword] 1
      expect (← battle).armies.mine.gold = 59
      expect (← battle).armies.mine.keep.forge matches .cold _ },
  { name := "囲んだ兵だけが、岩を回って命じた場所へ着く"
    start := field #[soldier .sword (beforeHome (-250) 0), soldier .sword (beforeHome (-230) 20), soldier .bow (beforeHome (-80) 0)]
    script := do
      aim .select [← onScreen (beforeHome (-270) (-20)), ← onScreen (beforeHome (-210) 40)]
      expect (← battle).chosen.size = 2
      let goal := beforeHome (-360) 60
      aim .order [← onScreen goal]
      wait 500
      let b ← battle
      let there := b.armies.mine.refs fun t => Vec2.dist t.pos goal < 40
      expect there.size = 2 },
  { name := "働き手と兵を一緒に囲むと、兵だけを選ぶ"
    start := field #[soldier .sword (beforeHome (-100) 0), .raised .worker (beforeHome (-120) 0) { side := .mine, number := 3 }]
    script := do
      aim .select [← onScreen (beforeHome (-180) (-60)), ← onScreen (beforeHome (-60) 60)]
      let b ← battle
      expect b.chosen.size = 1
      expect b.chosen.all fun r => (b.armies.mine.units.get r).isSoldier },
  { name := "選んだ働き手に鉱石を指すと、掘りに行く"
    start := field #[worker (beforeHome (-100) 0) { side := .mine, number := 3 }]
    script := do
      click (← onScreen (beforeHome (-100) 0))
      let near : OreId := { side := .mine, number := 0 }
      aim .order [← onScreen near.place]
      let b ← battle
      expect b.armies.mine.units.any fun t => match t.role with | .worker (.heading h) => h.ore = near | _ => false },
  { name := "手元の枠を右ボタンで押しても、兵は動かない"
    start := field #[soldier .sword (beforeHome (-100) 0)]
    script := do
      hold [.everyone] 1
      expect (← battle).chosen.size = 1
      aim .order [⟨170, 445⟩]
      expect (← battle).armies.mine.units.any fun t => match t.role with | .soldier s => s.isGuarding | _ => false },
  { name := "地図を押すと、その場所を見る"
    start := field
    script := do
      let before := (← battle).desk.eye
      click ⟨30, 450⟩
      expect Vec2.dist (← battle).desk.eye before > 300 },
  { name := "戦いながら進む兵は、途中の敵を倒す"
    start := field #[soldier .sword (beforeHome (-90) 0), soldier .sword (beforeHome (-90) 30)] #[soldier .sword (beforeHome (-230) 0)]
    script := do
      hold [.everyone] 1
      aim .order [← onScreen (beforeHome (-330) 0)]
      waitFor "倒す" 600 fun _ cues => fallenOf .theirs cues = 1 },
  { name := "一番近い敵が岩の裏にいても、見えている敵へ向かう"
    start := field #[soldier .bow (beforeHome (-280) (-195))] #[soldier .sword (beforeHome (-280) (-30)), soldier .sword (beforeHome (-450) (-215))]
    script := do
      wait 10
      expect (← battle).armies.mine.units.any fun t => t.pos.x < home.x - 285 },
  { name := "急いで進む兵は、敵がいても止まらない"
    start := field #[soldier .bow (beforeHome (-90) 0)] #[worker (beforeHome (-150) 60) { side := .mine, number := 3 }]
    script := do
      hold [.manner] 1
      hold [.everyone] 1
      let goal := beforeHome (-330) 0
      aim .order [← onScreen goal]
      waitFor "着く" 240 fun w _ => w.phase.battle?.any fun b => b.armies.mine.units.any fun t => Vec2.dist t.pos goal < 20 },
  { name := "選んでいた兵が倒れると、選択から外れる"
    start := field #[soldier .bow (beforeHome (-300) 0)] (Array.replicate 5 (soldier .sword (beforeHome (-330) 0)))
    script := do
      hold [.everyone] 1
      expect (← battle).chosen.size = 1
      waitFor "倒れる" 300 fun _ cues => fallenOf .mine cues = 1
      expect (← battle).chosen.size = 0 },
  { name := "相手のとりでを落とすと勝ち、決定で題名へ戻る"
    start := field #[soldier .sword (keepPlace .theirs + ⟨70, 0⟩)] (theirKeep := 12)
    script := do
      waitFor "勝つ" 200 fun _ cues => cues.any (· matches .won)
      ui [.accept] 1
      expect (← world).phase matches .title _ }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
