import Igata
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def finite (v : Vec2) : Bool := v.x.isFinite && v.y.isFinite

def positions (b : Battle) : Array Vec2 :=
  let p := b.props
  #[b.hero.pos] ++ b.foes.filterMap (some ·.pos) ++ p.shots.map (·.pos) ++ p.gems.map (·.pos) ++ p.fruits.map (·.pos) ++ p.loots.map (·.pos)

def sorted (parts : List Part) : List Nat := (parts.map Part.place).mergeSort

def laws : Array Law := #[
  { name := "位置は、いつも数のまま"
    holds _ after _ := do
      if let some b := after.phase.battle? then expect ((positions b).filter (!finite ·)).size = 0 },
  { name := "敵の通し番号は、重ならない"
    holds _ after _ := do
      if let some b := after.phase.battle? then
        for (a, next) in b.names.zip (b.names.extract 1 b.names.size) do expect a < next
        if let some last := b.names.back? then expect last < b.nextName },
  { name := "部品は、拾った時だけ増え、減ることはない"
    holds before after _ := do
      let found := match before.phase, after.phase with
        | .running r, .running r' => r'.battle.found.extract r.battle.found.size
        | .running r, .over o => o.battle.found.extract r.battle.found.size
        | _, _ => #[]
      expect sorted after.kept.garden.parts = sorted (found.toList ++ before.kept.garden.parts) },
  { name := "ランの間、木の形は変わらない"
    holds before after _ := do
      if let .running _ := before.phase then
        expect after.kept.garden.tree.parts.length = before.kept.garden.tree.parts.length },
  { name := "咲いた花は、しぼまない"
    holds before after _ := do
      if let (.running r, some b) := (before.phase, after.phase.battle?) then
        expect r.battle.canopy.flowers ≤ b.canopy.flowers }]

def part (skill : Skill) (need : Need) : Part := { skill, need }
def one (skill : Skill) (need : Need) : Twig height := .graft ⟨skill, need⟩ .bud .bud
def treeOf (left : Twig height) (middle right : Twig height := .bud) : Tree := { left, middle, right }

def arena (tree : Tree) (foes : Array Enemy.Alive := #[]) (props : Props (.range foes.size) := {}) : World :=
  let battle : Battle := { Battle.fresh tree with names := .range foes.size, foes := .numbered foes, props, nextName := foes.size }
  let running := (Phase.Tending.wake.depart tree).advance (.ongoing battle)
  { rng := ⟨1⟩, phase := running.any, kept := { Kept.fresh with garden := { tree, bag := [] } }, effects := {} }

def battle : Script World Cue Battle := do
  let some b := (← world).phase.battle? | throw "戦いが始まっていない"
  return b

def gemAt (pos : Vec2) (worth : Pos) : Gem := { pos, worth }
def blooming (_ : World) (cues : Array Cue) : Bool := cues.any (· matches .bloom _)
def fullArsenal (twig : Twig height) : Arsenal := (Canopy.full (treeOf twig)).arsenal
def firstOf (limb : Limb) : Spot := { limb, address := .here }

def scenarios : Array Scenario := #[
  { name := "経験値がたまると、スキルが咲く"
    start := arena (treeOf (one .power .xp)) (props := { gems := #[gemAt .zero 10] })
    script := do
      wait 1
      expect (← battle).canopy.flowers = 1
      expect (← battle).canopy.arsenal.power = 1 },
  { name := "経験値は、待っている枝で山分けになる"
    start := arena (treeOf (one .power .xp) (one .shot .xp)) (props := { gems := #[gemAt .zero 10, gemAt ⟨200, 0⟩ 10] })
    script := do
      wait 1
      expect (← battle).canopy.flowers = 0
      hold [.walk .right] 90
      expect (← battle).canopy.flowers = 2 },
  { name := "実りは、1粒ずつ拾っても効く"
    start := arena (treeOf (.graft ⟨.harvest, .still⟩ (.graft ⟨.power, .xp⟩ .bud .bud) .bud))
      (props := { gems := (Array.range 27).map fun i => gemAt ⟨200 + 60 * i.fastFloat, 0⟩ 1 })
    script := do
      waitFor "実りが咲く" 200 blooming
      hold [.walk .right] 900
      expect (← battle).canopy.arsenal.power = 1 },
  { name := "何体に触れられても、傷は1体分"
    start := arena (treeOf .bud) (.replicate 6 (.spawn ⟨5, 0⟩ .grunt 1000))
    script := do
      wait 2
      expect (← battle).hero.health.now.val = 9 },
  { name := "親が咲くまで、子の条件は進まない"
    start := arena (treeOf (.graft ⟨.power, .fruit⟩ (.graft ⟨.shot, .still⟩ .bud .bud) .bud))
    script := do
      wait 200
      expect (← battle).canopy.flowers = 0
      expect (← battle).canopy.left matches .waiting .. },
  { name := "立ち止まる条件は、歩いている間は進まない"
    start := arena (treeOf (one .power .still))
    script := do
      hold [.walk .left] 170
      expect (← battle).canopy.flowers = 0
      waitFor "咲く" 181 blooming },
  { name := "無傷の条件は、傷つくと初めからになる"
    start := arena (treeOf (one .power .unhurt)) #[.spawn ⟨5, 0⟩ .grunt 1000]
    script := do
      wait 400
      expect (← battle).hero.health.now.val < 10
      match (← battle).canopy.left with
      | .waiting _ left _ => expect left.val > 400
      | _ => throw "もう咲いている" },
  { name := "倍化は、すぐ下のスキルだけを2倍にする"
    start := arena (treeOf .bud)
    script := do
      let a := fullArsenal (.graft ⟨.double, .xp⟩ (.graft ⟨.power, .xp⟩ (.graft ⟨.haste, .xp⟩ .bud .bud) .bud) .bud)
      expect a.power = 2
      expect a.haste = 1 },
  { name := "倍化を重ねると、4倍になる"
    start := arena (treeOf .bud)
    script := do
      expect (fullArsenal (.graft ⟨.double, .xp⟩ (.graft ⟨.double, .xp⟩ (.graft ⟨.power, .xp⟩ .bud .bud) .bud) .bud)).power = 4 },
  { name := "写しは、すぐ上のスキルになる"
    start := arena (treeOf .bud)
    script := do
      expect (fullArsenal (.graft ⟨.blade, .xp⟩ (.graft ⟨.mimic, .xp⟩ .bud .bud) .bud)).blade = 2
      expect (fullArsenal (one .mimic .xp)).shot = 2 },
  { name := "促しの下では、条件が半分になる"
    start := arena (treeOf .bud)
    script := do
      let below := Sap.root.below ⟨.hurry, .xp⟩
      expect (below.goal .xp).val * 2 = ({ below with hurry := 0 }.goal .xp).val },
  { name := "部品を運ぶ敵を倒すと、部品を拾えて、切り上げても残る"
    start := arena (treeOf .bud) #[.carry ⟨60, 0⟩ ⟨.thunder, .fruit⟩ 1]
    script := do
      waitFor "部品を拾う" 200 fun _ cues => cues.any (· matches .loot _)
      hold [.leave] 1
      expect (← world).phase matches .over _
      expect (← world).kept.garden.bag = [part .thunder .fruit] },
  { name := "力尽きると、成績が残り、庭へ帰れる"
    start := arena (treeOf .bud) #[.spawn ⟨5, 0⟩ .brute 100000]
    script := do
      waitFor "力尽きる" 900 fun _ cues => cues.any (· matches .dead)
      expect (← world).kept.best.steps > 0
      ui [.accept] 1
      expect (← world).phase matches .tending _ },
  { name := "継いだ部品は手持ちから減り、上から継ぐと前の部品が戻る"
    start := arena (treeOf .bud)
    script := do
      let g : Garden := { tree := treeOf .bud, bag := [⟨.power, .xp⟩, ⟨.shot, .xp⟩] }
      let some (g, none) := g.plant (firstOf .left) ⟨.power, .xp⟩ | throw "芽に継げない"
      expect g.bag = [part .shot .xp]
      let some (g, some old) := g.plant (firstOf .left) ⟨.shot, .xp⟩ | throw "入れ替えられない"
      expect old = part .power .xp
      expect g.bag = [part .power .xp] },
  { name := "枝の無い所と、手持ちに無い部品は継げない"
    start := arena (treeOf .bud)
    script := do
      let g : Garden := { tree := treeOf .bud, bag := [⟨.power, .xp⟩] }
      expect (g.plant { limb := .left, address := .under .left .here } ⟨.power, .xp⟩).isNone
      expect (g.plant (firstOf .left) ⟨.shot, .xp⟩).isNone },
  { name := "根元の部品を抜くと、先の枝の部品も手持ちに戻る"
    start := arena (treeOf .bud)
    script := do
      let g := Garden.fresh.uproot (firstOf .middle)
      expect g.bag.length = Garden.fresh.bag.length + 2
      expect sorted g.parts = sorted Garden.fresh.parts }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
