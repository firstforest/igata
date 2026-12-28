import Igata
import Game.Dump
import Game.Step
namespace Test
open Igata Game Script

variable [Tuning]

abbrev Law := Igata.Law World Cue
abbrev Scenario := Igata.Scenario World Cue

def Battle.held (b : Battle) : Array (Body.Held b.names) := b.bodies.filterMap Body.held?

def seedsIn (b : Battle) : Array SeedId := b.bodies.filterMap Body.seed ++ b.sprouts.map (·.id)

def positions (b : Battle) : Array Vec2 :=
  #[b.hero.pos] ++ b.bodies.filterMap fun
    | .prowling p => some p.pos | .lying l => some l.pos | .flying f => some f.pos | .held _ | .broken _ => none

def during (before after : World) (check : Battle → Battle → Except String Unit) : Except String Unit :=
  match before.phase, after.phase.battle? with
  | .playing p, some b => check p.battle b
  | _, _ => return

def laws : Array Law := #[
  { name := "手に持つのは、多くて2つで、同じ操作で投げる"
    holds before after _ := during before after fun _ b => do expect (Battle.held b).size ≤ 2 && (Battle.held b).all fun h => (Battle.held b).all (·.trigger = h.trigger) },
  { name := "持っている物は、いまのレベル以下の重さ"
    holds before after _ := during before after fun _ b => do
      for h in Battle.held b do
        expect h.load.weight ≤ b.hero.level.val
        expect h.load.grip.val ≤ b.hero.level.val },
  { name := "レベルは下がらない"
    holds before after _ := during before after fun a b => do expect a.hero.level.val ≤ b.hero.level.val },
  { name := "どれも、崖の中に入らない"
    holds before after _ := during before after fun _ b => do
      for p in positions b do
        expect p.x.isFinite && p.y.isFinite
        expect !b.terrain.isCliffAt p },
  { name := "同じ所から生えた体は、2つない"
    holds before after _ := during before after fun a b => do
      if b.clock % 30 = 0 && b.nextName > a.nextName || b.clock % 300 = 0 then
        let seeds := (seedsIn b).map (·.val)
        expect seeds.toList.eraseDups.length = seeds.size },
  { name := "通し番号は、重ならない"
    holds before after _ := during before after fun _ b => do
      for (a, next) in b.names.zip (b.names.extract 1 b.names.size) do expect a < next
      if let some last := b.names.back? then expect last < b.nextName }]

def home : Vec2 := (land.tiles.center land.start)
def nearHome (x y : Float) : Vec2 := home + ⟨x, y⟩

def fieldOf (hero : Hero) (plants : Array Plant) : World :=
  { phase := .playing (Phase.Title.boot.begin (.with hero plants)), kept := { records := .blank, theme := .endesga32 }, effects := {} }
def field (plants : Array Plant := #[]) (level : Level := .first) : World := fieldOf (.atLevel level home) plants
def wounded (level : Level) (pain : Nat) : Hero := let hero := Hero.atLevel level home; { hero with health := (hero.health.endure pain).getD hero.health }

def foe (species : Species) (x y : Float) : Plant := { kind := .foe species, pos := nearHome x y }
def thing (t : Thing) (x y : Float) : Plant := { kind := .thing t, pos := nearHome x y }
def twoOrcs : Array Plant := #[foe .orc 150 (-8), foe .orc 156 8]
def levelOf (n : Nat) (ok : 1 ≤ n ∧ n ≤ topLevel := by decide) : Level := ⟨n, ok⟩
def seedPlants (wanted : Seed → Bool) : Array Plant :=
  ((List.finRange land.seeds.size : List SeedId).filter fun (id : SeedId) => wanted id.seed).toArray.map fun (id : SeedId) => id.plant
def cornered : Hero := .atLevel (levelOf 5) ⟨30 * land.tiles.tileSize - 31, 8 * land.tiles.tileSize + 24⟩
def atWall (level : Level) : World :=
  { field with phase := .playing (Phase.Title.boot.begin (.with { cornered with level, health := .full level.health } #[])) }
def branchAt (x : Float) : Array Plant :=
  ((List.finRange land.seeds.size : List SeedId).find? fun (id : SeedId) => id.seed.kind = .thing .branch).toArray.map fun (id : SeedId) =>
    { id.plant with pos := nearHome x 0 }

def battle : Script World Cue Battle := do
  let some b := (← world).phase.battle? | throw "戦いが始まっていない"
  return b

def holding : Script World Cue Bool := return !(Battle.held (← battle)).isEmpty
def lying : Script World Cue (Array Thing) := return (← battle).bodies.filterMap fun | .lying l => some l.thing | _ => none
def healthOf (species : Species) : Script World Cue (Option Nat) := do
  let all := (← battle).bodies.filterMap fun | .prowling p => if p.species = species then some p.health.now.val else none | _ => none
  return all[0]?
def broke (kind : Kind) (cues : Array Cue) : Bool := (cues.flatMap Cue.wrecks).any (·.kind = kind)

def pointAt (x y : Float) : Script World Cue Unit := do
  hold [.click] 1 (pointing := (← battle).camera.toScreen (nearHome x y))

def foeWithin (reach : Float) (w : World) : Bool :=
  w.phase.battle?.any fun b => b.bodies.any fun | .prowling p => Vec2.dist p.pos b.hero.pos < reach | _ => false

def grip (steps : Nat := 2) : Script World Cue Unit := hold [.grab] steps
def gripTwo : Script World Cue Unit := do
  grip
  hold [.grab, .pair] 1
  grip
def release : Script World Cue Unit := wait 1

def faceDragon : Script World Cue Unit := do
  let b ← battle
  let to := b.bodies.foldRef none fun found _ body => match body with
    | .prowling p => if p.species = .dragon then some (p.pos - b.hero.pos).unit else found
    | _ => found
  let some to := to | return
  let across : List Action.Held := if to.x > 0.4 then [.walk .right] else if to.x < -0.4 then [.walk .left] else []
  let down : List Action.Held := if to.y > 0.4 then [.walk .down] else if to.y < -0.4 then [.walk .up] else []
  hold (across ++ down ++ [.grab]) 1

def reachable (level : Nat) : Tiles cols rows Bool := Id.run do
  let gates := land.seeds.filter fun s => s.gate && s.kind.weight > level
  let mut seen := Tiles.fill false
  let mut waiting := [land.start]
  for _ in [0:rows * cols] do
    let s :: rest := waiting | break
    waiting := rest
    for (dx, dy) in ([(1, 0), (-1, 0), (0, 1), (0, -1)] : List (Int × Int)) do
      if let some next := s.beside dx dy then
        unless land.tiles[next].isCliff || seen[next] || gates.any (·.spot = next) do
          seen := seen.set next true
          waiting := waiting ++ [next]
  return seen

def shownEarly : Species → Nat | .orc | .golem => 1 | .slime | .goblin | .dragon => 0

def hordeOf (b : Battle) : Nat := (b.bodies.filterMap fun | .prowling p => if p.origin.isHorde then some () else none | _ => none).size

def seenWide (spot : Spot) : World :=
  let battle := Battle.with (Hero.atLevel (levelOf 1) (land.tiles.center spot)) #[] .surging
  { field with phase := .playing (Phase.Title.boot.begin { battle with eye := { battle.eye with zoom := 0.4 } }) }

def scenarios : Array Scenario := #[
  { name := "行ける場所は、レベルが足りた時だけ広がる"
    start := field
    script := do
      let within (level : Nat) (s : Seed) : Bool := (reachable level)[s.spot]
      for (level, species) in [(1, Species.slime), (2, .goblin), (3, .orc), (4, .golem), (5, .dragon)] do
        let homes := land.seeds.filter (·.kind = .foe species)
        expect homes.any (within level)
        if species ≠ .goblin && level > 1 then expect (homes.filter (within (level - 1))).size = shownEarly species
      for s in land.seeds do expect s.gate || within 5 s },
  { name := "オークとゴーレムは、初めに行ける場所にも1体ずつ、気づかれない遠さにいる"
    start := field
    script := do
      for species in [Species.orc, .golem] do
        let near := land.seeds.filter fun s => s.kind = .foe species && (reachable 1)[s.spot]
        expect near.size = 1
        expect near.all fun s => Vec2.dist (land.tiles.center s.spot) home > species.sight + 60 },
  { name := "小石を掴んで投げると、スライムに当たる"
    start := field #[thing .pebble 20 0, foe .slime 200 0]
    script := do
      hold [.walk .right] 1
      grip
      expect (← holding)
      release
      expect !(← holding)
      waitFor "当たる" 40 fun _ cues => cues.any (· matches .hit _)
      expect (← healthOf .slime).isNone },
  { name := "重すぎる物は、掴もうとしても持てない"
    start := field #[thing .rock 30 0]
    script := do
      grip
      expect !(← holding)
      expect (← lying) = #[Thing.rock] },
  { name := "レベルが足りると、同じ岩を持てる"
    start := field #[thing .rock 30 0] (levelOf 2)
    script := do
      grip
      expect (← holding) },
  { name := "弱らせたゴブリンは、レベル1でも掴める"
    start := field #[thing .pebble 24 0, thing .pebble (-24) 0, foe .goblin 200 0]
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "当たる" 60 fun _ cues => cues.any (· matches .hit _)
      expect (← healthOf .goblin) = some 6
      waitFor "寄ってくる" 300 fun w _ => foeWithin 32 w
      grip
      expect (← holding) },
  { name := "持っている敵は、やがて抜け出す"
    start := field #[foe .slime 30 0]
    script := do
      grip 200
      expect (← holding)
      grip 60
      expect !(← holding)
      expect (← healthOf .slime) = some 6 },
  { name := "レベルに余裕があると、長く持てる"
    start := field #[foe .slime 30 0] (levelOf 3)
    script := do
      grip 320
      expect (← holding) },
  { name := "敵を投げると、投げた敵にも当たった敵にも傷が入る"
    start := field #[foe .goblin 30 0, foe .orc 220 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      grip
      release
      wait 60
      expect (← healthOf .orc).any (· < 30)
      expect (← healthOf .goblin).any (· < 14) },
  { name := "倒れた敵は吹き飛び、うしろの敵を巻き込む"
    start := field #[thing .barrel 36 0, foe .slime 200 0, foe .orc 330 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "吹き飛ぶ" 60 fun w _ => w.phase.battle?.any fun b => b.bodies.any fun | .flying f => (f.flight matches .blown) | _ => false
      expect (← healthOf .orc) = some 30
      wait 20
      expect (← healthOf .orc).any (· < 30) },
  { name := "投げると、まわりの敵が風で押しのけられる"
    start := field #[thing .rock 34 0, foe .orc (-50) 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      pointAt 34 0
      expect (← holding)
      let before := (← battle).bodies.filterMap fun | .prowling p => some p.pos.x | _ => none
      wait 5
      let after := (← battle).bodies.filterMap fun | .prowling p => some p.pos.x | _ => none
      expect (after[0]?.getD 0) < (before[0]?.getD 0) - 15 },
  { name := "静かな野原には群れが来ず、始めた戦いには押し寄せる"
    start := field
    script := do
      wait 300
      expect (hordeOf (← battle)) = 0 },
  { name := "群れは画面の外から現れ、決めた数で止まる"
    start := { field with phase := .playing (Phase.Title.boot.begin .fresh) }
    script := do
      for _ in [0:25] do
        wait 8
        let b ← battle
        expect hordeOf b ≤ crowding b.hero.level b.toppled (regionAt b.hero.pos)
      expect hordeOf (← battle) ≥ 8 },
  { name := "群れは、倒した数とレベルが増えるほど大きくなる"
    start := field
    script := do
      for region in [Region.field, .forest, .village, .waste, .nest] do
        for level in Level.all do
          expect crowding level 0 region < 20
          if let some next := level.next? then expect crowding level 1000 region < crowding next 1000 region
        expect crowding (levelOf 1) 30 region > crowding (levelOf 1) 0 region },
  { name := "クリックすると、掴んで、歩く向きと関係なくカーソルへ投げる"
    start := field #[thing .pebble 20 0, foe .slime (-60) 200]
    script := do
      hold [.walk .right] 1
      pointAt 300 0
      expect (← holding)
      pointAt 0 (-300)
      pointAt (-60) 200
      expect (← holding)
      release
      expect !(← holding)
      waitFor "当たる" 40 fun _ cues => cues.any (· matches .hit _)
      expect (← healthOf .slime).isNone },
  { name := "カーソルを動かすと、キーでもカーソルへ投げる"
    start := field #[thing .pebble 20 0]
    script := do
      let spot := (← battle).camera.toScreen (nearHome (-200) 0)
      let away := (← battle).camera.toScreen (nearHome (-200) 60)
      hold [.mouse] 1 (pointing := away)
      hold [.mouse, .grab] 1 (pointing := away)
      expect (← holding)
      expect ((← battle).aiming matches .ahead _)
      hold [.mouse, .grab] 1 (pointing := spot)
      hold [.mouse] 1 (pointing := spot)
      expect !(← holding)
      expect (← battle).hero.facing.x < -0.9 },
  { name := "カーソルを動かさなければ、向いている方へ投げる"
    start := field #[thing .pebble 20 0]
    script := do
      let spot := (← battle).camera.toScreen (nearHome (-200) 0)
      hold [.mouse, .grab] 2 (pointing := spot)
      hold [.mouse] 1 (pointing := spot)
      expect !(← holding)
      expect (← battle).hero.facing.x > 0.9 },
  { name := "予測線の終わりに、投げた物が落ちる"
    start := field #[thing .rock 30 0, thing .tree 230 6] (levelOf 2)
    script := do
      grip
      let some course := (← battle).foresee[0]? | throw "予測線が無い"
      expect course.path.size > 5
      waitFor "落ちる" 80 fun _ cues => cues.any (· matches .thud _)
      let some spot := (← get).lastCues.findSome? (fun | .thud places => places[0]? | _ => none) | throw "落ちた所が無い"
      expect Vec2.dist spot course.goal < 0.01 },
  { name := "掴んだまま二つ目を掴み、離すと二つとも並んで飛ぶ"
    start := field #[thing .pebble 20 0, thing .pebble (-22) 0, thing .pebble 0 26]
    script := do
      gripTwo
      expect (Battle.held (← battle)).size = 2
      gripTwo
      expect (← lying).size = 1
      release
      let flying := (← battle).bodies.filterMap fun | .flying f => some f.speed | _ => none
      expect flying.size = 2
      expect flying.all fun v => Vec2.dist v (flying[0]?.getD .zero) < 0.01 },
  { name := "右クリックでは、指した物を二つ目に掴む"
    start := field #[thing .pebble 20 0, thing .pebble (-18) 0, thing .branch 0 28]
    script := do
      hold [.walk .right] 1
      grip
      hold [.grab, .pairAt] 1 (pointing := (← battle).camera.toScreen (nearHome 0 28))
      expect (Battle.held (← battle)).any (·.cargo.kind = .thing .branch) },
  { name := "樽と一緒に投げた物は、当たるたびに爆発する"
    start := field #[thing .rock 34 0, thing .barrel (-34) 0, foe .orc 190 0, foe .orc 330 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      let mut bursts := 0
      for _ in [0:70] do
        wait 1
        bursts := bursts + ((← get).lastCues.filterMap fun | .blast blasts => some blasts.size | _ => none).foldl (· + ·) 0
      expect bursts = 3 },
  { name := "枝と一緒に投げた大岩は、遠くまで飛び、傷まずに手元へ戻る"
    start := field #[thing .boulder 50 0, thing .branch (-34) 0] (levelOf 4)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      waitFor "遠くへ行く" 40 fun w _ => w.phase.battle?.any fun b => b.bodies.any fun | .flying f => f.kind = .thing .boulder && Vec2.dist f.pos b.hero.pos > 250 | _ => false
      waitFor "二つとも落ちる" 90 fun w _ => w.phase.battle?.any fun b => !b.bodies.any (· matches .flying _)
      expect (← battle).bodies.any fun | .lying l => l.thing = .boulder && l.health.now = l.health.max && Vec2.dist l.pos home < 70 | _ => false },
  { name := "戻って来た重い物に、手元で押しのけられない"
    start := field #[thing .boulder 50 0, thing .branch (-34) 0] (levelOf 4)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      let stood := (← battle).hero.pos
      wait 130
      expect Vec2.dist (← battle).hero.pos stood < 0.01 },
  { name := "予測は、投げると壊れる小屋と、枝と投げれば戻って来る小屋を見分ける"
    start := field #[thing .hut 60 0, thing .branch (-34) 0] (levelOf 4)
    script := do
      hold [.walk .right] 1
      grip
      expect (← battle).foresee.map (·.breaks) = #[true]
      hold [.grab, .pair] 1
      grip
      expect (← battle).foresee.map (·.breaks) = #[false, false] },
  { name := "枝と一緒に投げた敵は、手元へ戻って落ちても傷む"
    start := field #[foe .orc 46 0, thing .branch (-34) 0] (levelOf 3)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      waitFor "オークが落ちる" 120 fun w _ => w.phase.battle?.any fun b => b.bodies.any (· matches .prowling _)
      expect (← healthOf .orc) = some (Species.orc.health.val - powerOf Species.orc.weight / 4) },
  { name := "小石と一緒に投げた塔は、小石の速さで飛ぶ"
    start := field #[thing .tower 60 0, thing .pebble (-34) 0] (levelOf 5)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      let speeds := (← battle).bodies.filterMap fun | .flying f => some f.speed.len | _ => none
      expect speeds.size = 2
      expect speeds.all fun v => (v - launchSpeed 1).abs < 0.01 },
  { name := "軽い相方を足しても、歩みは遅くならない"
    start := field
    script := do
      for heavy in [3, 4, 5] do expect paceWith (burdenOf heavy 1) = paceWith heavy },
  { name := "枝と一緒に投げた物は、自分のまわりを回って、うしろの敵にも当たる"
    start := field #[thing .rock 34 0, thing .branch (-24) 0, foe .orc (-100) 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      waitFor "当たる" 60 fun _ cues => cues.any (· matches .hit _)
      expect (← battle).bodies.any fun | .flying f => Vec2.dist f.pos home < 120 | _ => false },
  { name := "崖に付いて投げても、回る物は止まらず、うしろへ回る"
    start := field
    script := do
      for gap in [(17 : Float), 31, 65, 90] do
        let hero := Hero.atLevel (levelOf 2) ⟨30 * land.tiles.tileSize - gap, cornered.pos.y⟩
        let battle := Battle.with hero #[{ kind := .thing .rock, pos := hero.pos - ⟨34, 0⟩ }, { kind := .thing .branch, pos := hero.pos - ⟨0, 30⟩ }]
        let hands := battle.bodies.foldRef Hands.empty fun hands r body => match body.tryHold hero.level .button with | some held => hands.take { body := r, held } | none => hands
        let sight : Sight battle.names := { clock := 0, hero, bodies := battle.bodies, ground := battle.ground }
        for l in hands.launch Terrain.untouched hero ⟨1, 0⟩ do
          let path := (sight.course l.flying).path
          expect path.size ≥ 35
          expect path.any (·.x < hero.pos.x - 60)
          let still := (path.zip (path.extract 1 path.size)).filter fun (a, b) => Vec2.dist a b < 0.5
          expect still.size ≤ 2 },
  { name := "回る物は、道をふさぐ塔の向こうへは出ない"
    start := field #[thing .tower 70 0]
    script := do
      let b ← battle
      let sight : Sight b.names := { clock := 0, hero := b.hero, bodies := b.bodies, ground := b.ground }
      let rock := Body.Lying.grow (nearHome 20 0) .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 2).val then
        let flying := (rock.lift .button (levelOf 2) light).throw (some (.whirl 0)) home ⟨10, 0⟩ ⟨74, by decide⟩
        expect (sight.course flying).path.all fun p => !(p.x > home.x + 70 && (p.y - home.y).abs < 20) },
  { name := "回る物は、崖の角で手元に寄っても、回るのをやめない"
    start := field
    script := do
      let corner := land.tiles.center { x := ⟨1, by decide⟩, y := ⟨1, by decide⟩ }
      let battle := Battle.with (Hero.atLevel (levelOf 2) corner) #[] .still
      let sight : Sight battle.names := { clock := 0, hero := battle.hero, bodies := battle.bodies, ground := battle.ground }
      let rock := Body.Lying.grow corner .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 2).val then
        let flying := (rock.lift .button (levelOf 2) light).throw (some (.whirl 0)) corner ⟨10, 0⟩ ⟨120, by decide⟩
        expect (sight.course flying).path.size ≥ 35 },
  { name := "回る物は、手元で止まっていても、敵を外へ押し飛ばす"
    start := field #[foe .orc 30 0, foe .slime 0 0]
    script := do
      let b ← battle
      let sight : Sight b.names := { clock := 0, hero := { b.hero with facing := ⟨1, 0⟩ }, bodies := b.bodies, ground := b.ground }
      let rock := Body.Lying.grow home .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 2).val then
        let flying := (rock.lift .button (levelOf 2) light).throw (some (.whirl 0)) home .zero ⟨120, by decide⟩
        let landed := (sight.soar flying).landed
        expect landed.size = 2
        expect landed.all fun (_, hit) => hit.push.vec.x > 5 },
  { name := "回る物は、斜めにある塔のそばでも止まらない"
    start := field #[thing .tower 42 42]
    script := do
      let b ← battle
      let rock := Body.Lying.grow (nearHome (-20) 0) .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 2).val then
        let flying := (rock.lift .button (levelOf 2) light).throw (some (.whirl 0)) home ⟨-10, 0⟩ ⟨120, by decide⟩
        for away in [(⟨0, 0⟩ : Vec2), ⟨50, 100⟩, ⟨84, 84⟩] do
          let sight : Sight b.names := { clock := 0, hero := { b.hero with pos := home + away }, bodies := b.bodies, ground := b.ground }
          let path := (sight.course flying).path
          let steps := (path.zip (path.extract 1 path.size)).map fun (a, b) => Vec2.dist a b
          expect (steps.filter (· < 0.5)).size ≤ 2
          expect steps.all (· < 31) },
  { name := "二つとも、歩きながら投げても同じ向きに回る"
    start := field #[thing .rock 34 0, thing .branch (-24) 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      gripTwo
      hold [.walk .up] 7
      let b ← battle
      let turns := b.bodies.filterMap fun
        | .flying f => let out := f.pos - b.hero.pos; some (decide (out.x * f.speed.y - out.y * f.speed.x > 0)) | _ => none
      expect turns = #[true, true]
      let spots := b.bodies.filterMap fun | .flying f => some (f.pos - b.hero.pos) | _ => none
      expect (spots[0]?.getD Vec2.zero).x > 0 && Vec2.dist (spots[0]?.getD Vec2.zero) ((spots[1]?.getD Vec2.zero) * (-1 : Float)) < 20 },
  { name := "弾む技では、敵も体1つ分ずつしか傷まない"
    start := field #[foe .goblin 30 0, foe .slime (-28) 0, foe .orc 170 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      let hurt := (← battle).bodies.filterMap fun | .flying f => if f.kind = .foe .goblin then some f.health.now.val else none | _ => none
      waitFor "当たる" 40 fun _ cues => cues.any (· matches .hit _)
      wait 1
      let left := (← battle).bodies.filterMap fun | .flying f => if f.kind = .foe .goblin then some f.health.now.val else none | _ => none
      expect hurt = #[14] && left.all (· ≥ 11) && left.size = 1 },
  { name := "スライムと一緒に投げた物も、横の敵へ弾む"
    start := field #[thing .rock 34 0, foe .slime (-28) 0, foe .orc 190 0, foe .orc 200 170] (levelOf 2)
    script := do
      hold [.walk .right] 1
      gripTwo
      release
      let mut turned := false
      for _ in [0:50] do
        wait 1
        turned := turned || (← battle).bodies.any fun | .flying f => f.kind = .thing .rock && f.speed.y.abs > 5 | _ => false
      expect turned },
  { name := "枝は遠くまで飛んで、手元へ戻る"
    start := field #[thing .branch 20 0]
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "遠くへ行く" 40 fun w _ => w.phase.battle?.any fun b => b.bodies.any fun | .flying f => Vec2.dist f.pos b.hero.pos > 250 | _ => false
      waitFor "落ちる" 80 fun _ cues => cues.any (· matches .thud _)
      expect (← battle).bodies.any fun | .lying l => Vec2.dist l.pos home < 40 | _ => false },
  { name := "投げたスライムは、当たった敵から横の敵へ弾む"
    start := field #[foe .slime 26 0, foe .orc 190 0, foe .orc 200 170]
    script := do
      hold [.walk .right] 1
      grip
      release
      wait 45
      let hurt := (← battle).bodies.filterMap fun | .prowling p => if p.species = .orc then some (decide (p.health.now ≠ p.health.max)) else none | _ => none
      expect hurt = #[true, true] },
  { name := "投げたスライムは、崖で跳ね返る"
    start := fieldOf { cornered with facing := ⟨1, 0⟩ } #[{ kind := .foe .slime, pos := cornered.pos - ⟨40, 0⟩ }]
    script := do
      grip
      hold [.walk .right, .grab] 1
      release
      wait 24
      expect (← battle).bodies.any fun | .flying f => f.speed.x < 0 | _ => false },
  { name := "崖へ斜めに当たると、崖に向かう分だけ跳ね返る"
    start := fieldOf cornered #[]
    script := do
      let atWall : Vec2 := ⟨30 * land.tiles.tileSize - 4, cornered.pos.y⟩
      let speed : Vec2 := ⟨6, 10.4⟩
      let after := bouncedOff (Terrain.untouched.cliffPush atWall speed) speed
      expect Vec2.dist after ⟨-6, 10.4⟩ < 0.01 },
  { name := "崖に当てた岩は、すぐ止まって拾える"
    start := fieldOf cornered #[{ kind := .thing .rock, pos := cornered.pos - ⟨45, 0⟩ }]
    script := do
      grip
      hold [.walk .right, .grab] 1
      release
      wait 12
      expect (← lying) = #[Thing.rock] },
  { name := "弾んだスライムは、崖の向こうの敵を狙わない"
    start := fieldOf cornered #[{ kind := .foe .slime, pos := cornered.pos - ⟨45, 0⟩ }]
    script := do
      let b ← battle
      let sight : Sight b.names := { clock := 0, hero := b.hero, bodies := b.bodies, ground := b.ground }
      let some g := b.bodies.foldRef none fun found _ body => found <|> (body.tryHold b.hero.level .button) | throw "掴めない"
      let flying := g.throw none b.hero.pos ⟨12, 0⟩ ⟨40, by decide⟩
      expect sight.clearWay flying cornered.pos (cornered.pos - ⟨90, 0⟩)
      expect !sight.clearWay flying cornered.pos (cornered.pos + ⟨120, 0⟩) },
  { name := "岩は、落ちたあとも転がって先の敵に当たる"
    start := field #[thing .rock 34 0, foe .orc 470 0] (levelOf 2)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "当たる" 76 fun _ cues => cues.any (· matches .hit _) },
  { name := "押している間は歩いても持ち続け、離すと投げる"
    start := field #[thing .pebble 20 0]
    script := do
      grip
      hold [.walk .right, .grab] 60
      expect (← holding)
      hold [.walk .right] 1
      expect !(← holding) },
  { name := "掴んだ操作を離すと、ほかの操作を押したままでも投げる"
    start := field #[thing .pebble 90 0]
    script := do
      hold [.walk .right, .click] 30
      expect !(← holding)
      hold [.click, .grab] 2
      expect (← holding)
      hold [.click] 1
      expect !(← holding) },
  { name := "投げると同時に別の操作を押すと、次の物を掴む"
    start := field #[thing .pebble 20 0, thing .branch (-24) 0]
    script := do
      hold [.walk .right] 1
      grip
      let branch := (← battle).camera.toScreen (nearHome (-24) 0)
      hold [.click, .mouse] 1 (pointing := branch)
      expect (← battle).hero.facing.x > 0.9
      let away := (← battle).camera.toScreen (nearHome 0 200)
      hold [.click] 1 (pointing := away)
      expect ((← battle).aiming.mouse.map (·.vec)).any (Vec2.dist · away.vec < 0.01)
      expect (Battle.held (← battle)).map (·.cargo.kind) = #[Kind.thing .branch] },
  { name := "投げると同時に素早くクリックしても、指した物を掴む"
    start := field #[thing .pebble 20 0, thing .pebble (-18) 0, thing .branch 0 26]
    script := do
      hold [.walk .right] 1
      grip
      pointAt 0 26
      wait 1
      expect (Battle.held (← battle)).map (·.cargo.kind) = #[Kind.thing .branch]
      wait 1
      expect (← battle).hero.facing.y > 0.9 },
  { name := "手が空いたまま押し続けても、近づいた物を勝手に掴まない"
    start := field #[thing .pebble 90 0]
    script := do
      hold [.walk .right, .grab] 30
      expect !(← holding)
      hold [.walk .right] 1
      grip
      expect (← holding) },
  { name := "手の届く物をクリックすると、いちばん近くなくてもそれを掴む"
    start := field #[thing .pebble 20 0, thing .branch (-26) 0]
    script := do
      pointAt (-26) 0
      expect (← lying) = #[Thing.pebble] },
  { name := "重すぎる物をクリックしても、近くの別の物は掴まない"
    start := field #[thing .rock 30 0, thing .pebble (-22) 0]
    script := do
      pointAt 30 0
      expect !(← holding)
      expect (← lying).size = 2 },
  { name := "重い物は、何体もなぎ倒す"
    start := field #[thing .boulder 50 0, foe .slime 160 0, foe .slime 190 5, foe .slime 215 (-5)] (levelOf 4)
    script := do
      hold [.walk .right] 1
      grip
      release
      wait 60
      expect (← healthOf .slime).isNone },
  { name := "樽は当たると爆発し、まわりも巻き込む"
    start := field #[thing .barrel 36 0, foe .slime 200 0, foe .slime 200 70] (levelOf 2)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "爆発する" 60 fun _ cues => cues.any (· matches .blast _)
      wait 2
      expect (← healthOf .slime).isNone },
  { name := "小屋は壊れて、岩が3つ残る"
    start := field #[thing .hut 60 0] (levelOf 4)
    script := do
      grip
      release
      wait 40
      expect (← lying) = #[Thing.rock, .rock, .rock] },
  { name := "当たるほど耐久が減り、尽きると飛んでいる途中で砕ける"
    start := field (#[thing .pebble 20 0] ++ twoOrcs)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "砕ける" 30 fun _ cues => broke (.thing .pebble) cues
      expect (← lying).isEmpty },
  { name := "塔は、敵に当たらなくても2回投げると崩れる"
    start := field #[thing .tower 70 0] (levelOf 5)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "落ちる" 60 fun _ cues => cues.any (· matches .thud _)
      expect (← lying) = #[Thing.tower]
      for _ in [0:120] do
        unless ← holding do
          hold [.walk .right] 1
          grip
      expect (← holding)
      release
      waitFor "崩れる" 60 fun _ cues => broke (.thing .tower) cues },
  { name := "どの技で投げても、当てた物の耐久が減る"
    start := field #[foe .orc 40 0]
    script := do
      let b ← battle
      let sight : Sight b.names := { clock := 0, hero := b.hero, bodies := b.bodies, ground := b.ground }
      let rock := Body.Lying.grow home .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 2).val then
        for combo in [none, some Combo.bomb, some (.whirl 0), some .bounce, some .twin] do
          let flying := (rock.lift .button (levelOf 2) light).throw combo home ⟨10, 0⟩ ⟨60, by decide⟩
          let left := match (sight.soar flying).body with | .flying f => some f.health.now.val | _ => none
          expect left = some (Thing.rock.toughness.val - 2 * Species.orc.weight) },
  { name := "レベル5なら壁を引き抜いて持て、抜いた所を通れる"
    start := atWall (levelOf 5)
    script := do
      let hero := (← battle).hero
      hold [.walk .right] 1
      grip 3
      expect (Battle.held (← battle)).map (·.cargo.kind) = #[Kind.thing .wall]
      release
      waitFor "落ちる" 60 fun _ cues => cues.any (· matches .thud _)
      hold [.walk .right] 60
      expect (← battle).hero.pos.x > hero.pos.x + 110 },
  { name := "レベルが足りないと、壁は抜けず、通れない"
    start := atWall (levelOf 4)
    script := do
      hold [.walk .right] 1
      grip 3
      expect !(← holding)
      hold [.walk .right] 60
      expect (← battle).hero.pos.x < 30 * land.tiles.tileSize },
  { name := "壁をクリックすると、近くの物より壁を掴む"
    start := { field with phase := .playing (Phase.Title.boot.begin (.with cornered #[{ kind := .thing .pebble, pos := cornered.pos - ⟨40, 0⟩ }])) }
    script := do
      hold [.click] 3 (pointing := (← battle).camera.toScreen ⟨30 * land.tiles.tileSize + 10, cornered.pos.y⟩)
      expect (Battle.held (← battle)).map (·.cargo.kind) = #[Kind.thing .wall] },
  { name := "遠くをクリックしても、向いている壁は抜かない"
    start := atWall (levelOf 5)
    script := do
      hold [.walk .right] 1
      hold [.click] 3 (pointing := (← battle).camera.toScreen (cornered.pos + ⟨300, 0⟩))
      expect !(← holding) },
  { name := "カーソルで狙っている時は、キーでも指した壁だけを抜く"
    start := atWall (levelOf 5)
    script := do
      let toScreen (p : Vec2) : Script World Cue OnScreen := return (← battle).camera.toScreen p
      hold [.walk .right] 1
      hold [.mouse] 1 (pointing := ← toScreen (cornered.pos - ⟨200, 0⟩))
      hold [.mouse] 1 (pointing := ← toScreen (cornered.pos - ⟨250, 0⟩))
      hold [.mouse, .grab] 3 (pointing := ← toScreen (cornered.pos - ⟨250, 0⟩))
      expect !(← holding)
      hold [.mouse] 1 (pointing := ← toScreen (cornered.pos + ⟨44, 0⟩))
      hold [.mouse, .grab] 3 (pointing := ← toScreen (cornered.pos + ⟨44, 0⟩))
      expect (← holding) },
  { name := "壁の手前に立つ塔の、上の方をクリックすると、塔を掴む"
    start :=
      let below : Vec2 := land.tiles.center { x := ⟨20, by decide⟩, y := ⟨1, by decide⟩ } + ⟨0, 72⟩
      { field with phase := .playing (Phase.Title.boot.begin (.with (.atLevel (levelOf 5) (below + ⟨60, 0⟩)) #[{ kind := .thing .tower, pos := below }])) }
    script := do
      let b ← battle
      let top := (b.bodies.filterMap fun | .lying l => some (l.pos - ⟨0, 60⟩) | _ => none)[0]?.getD .zero
      expect b.terrain.isCliffAt top
      hold [.click] 3 (pointing := b.camera.toScreen top)
      expect (Battle.held (← battle)).map (·.cargo.kind) = #[Kind.thing .tower] },
  { name := "地図の縁の壁は、抜けない"
    start := field
    script := do
      for s in (Igata.Spot.all : List Spot) do
        if (Game.Spot.inner? s).isNone then expect (Terrain.untouched.wallAt (land.tiles.center s)).isNone },
  { name := "減った耐久は、落ちても戻らない"
    start := field #[thing .pebble 20 0, foe .slime 120 0]
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "落ちる" 60 fun _ cues => cues.any (· matches .thud _)
      let left := (← battle).bodies.filterMap fun | .lying l => some l.health.now.val | _ => none
      expect left = #[1] },
  { name := "自分のレベルより軽い敵に当てた時と、レベル5では、傷みが半分になる"
    start := field #[foe .orc 40 0]
    script := do
      let b ← battle
      let dragons := (Battle.with b.hero #[foe .dragon 40 0]).ground
      let boulder := Body.Lying.grow home .boulder .loose
      if light : Thing.boulder.weight ≤ (levelOf 4).val then
        let flying := (boulder.lift .button (levelOf 4) light).throw none home ⟨10, 0⟩ ⟨60, by decide⟩
        let wearBy (level : Level) := (b.ground.around 200 home).map (flying.wearOn level)
        expect wearBy (levelOf 3) = #[2 * Species.orc.weight]
        expect wearBy (levelOf 4) = #[Species.orc.weight]
      let rock := Body.Lying.grow home .rock .loose
      if light : Thing.rock.weight ≤ (levelOf 5).val then
        let flying := (rock.lift .button (levelOf 5) light).throw none home ⟨10, 0⟩ ⟨60, by decide⟩
        expect (dragons.around 200 home).map (flying.wearOn (levelOf 5)) = #[Species.dragon.weight] },
  { name := "投げて折れた枝は、元の所にまた生える"
    start := field (branchAt 24 ++ twoOrcs)
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "折れる" 60 fun _ cues => broke (.thing .branch) cues
      wait 450
      expect (← lying).isEmpty
      wait 60
      expect (← lying) = #[Thing.branch] },
  { name := "倒すと経験値が入り、レベルが上がって体力が戻る"
    start := field (#[thing .boulder 50 0] ++ (Array.range 4).map fun i => foe .goblin (150 + 22 * i.fastFloat) 0) (levelOf 4)
    script := do
      hold [.walk .right] 1
      grip
      release
      wait 60
      expect (← battle).hero.xp = 12 },
  { name := "ゴブリンは、小石を蹴ってくる"
    start := field #[foe .goblin 230 0, thing .pebble 215 40]
    script := do
      waitFor "蹴る" 400 fun _ cues => cues.any (· matches .kick) },
  { name := "ゴブリンは、道をふさぐ岩を蹴らない"
    start := field ((seedPlants fun s => s.gate && s.kind = .thing .rock).map (fun p => { p with pos := nearHome 215 40 }) ++ #[foe .goblin 230 0])
    script := do
      for _ in [0:300] do
        wait 1
        expect !(← get).lastCues.any (· matches .kick) },
  { name := "持てた敵には、かまれない"
    start := field #[foe .slime 27 0]
    script := do
      grip
      expect (← holding)
      expect (← battle).hero.health.now.val = (← battle).hero.health.max.val },
  { name := "壁ぎわで抜け出すドラゴンは、壁の向こうへ出ない"
    start := fieldOf cornered #[]
    script := do expect (Terrain.untouched.besideHero cornered (.foe .dragon)).x < 30 * land.tiles.tileSize },
  { name := "狙われた小石を先に掴むと、ゴブリンはあきらめる"
    start := field #[foe .goblin 200 0, thing .pebble 25 0]
    script := do
      grip
      expect (← holding)
      grip 60
      expect !((← battle).bodies.any fun | .prowling p => (p.mind matches .fetch _) | _ => false) },
  { name := "元気なドラゴンは、レベル5でも掴めない"
    start := field #[foe .dragon 70 0] (levelOf 5)
    script := do
      grip
      expect !(← holding) },
  { name := "群れは、見えている所には現れも消えもしない"
    start := { field with phase := .playing (Phase.Title.boot.begin (.with (.atLevel (levelOf 2) (land.tiles.center { land.start with x := ⟨2, by decide⟩ })) #[] .surging)) }
    script := do
      let mut before : Array Nat := #[]
      for _ in [0:400] do
        let camera := (← battle).camera
        let past := before
        hold [.walk .down] 1
        let b ← battle
        let fresh := b.bodies.foldRef #[] fun all r body => match body with
          | .prowling p => if !past.contains r.name && camera.sees p.pos 0 then all.push r.name else all
          | _ => all
        if !past.isEmpty then expect fresh.isEmpty
        before := b.names },
  { name := "場所の境目でも、群れは決めた数を超えない"
    start :=
      let hero := Hero.atLevel (levelOf 5) (land.tiles.center { x := ⟨31, by decide⟩, y := ⟨8, by decide⟩ })
      let neighbours : Array Plant := (Array.range horde.nat).map fun i =>
        { kind := .foe .golem, origin := .horde, pos := hero.pos - ⟨110 + 4 * (i % 20).fastFloat, 4 * (i / 20).fastFloat - 24⟩ }
      { field with phase := .playing (Phase.Title.boot.begin (.with hero neighbours .surging)) }
    script := do
      for _ in [0:24] do
        wait 8
        expect hordeOf (← battle) ≤ horde.nat },
  { name := "場所がすべて見えていても、群れは来て居続ける"
    start := seenWide { x := ⟨42, by decide⟩, y := ⟨11, by decide⟩ }
    script := do
      wait 20
      expect hordeOf (← battle) > 8 },
  { name := "見えない所が遠くても、群れは来て居続ける"
    start := seenWide { x := ⟨24, by decide⟩, y := ⟨2, by decide⟩ }
    script := do
      wait 20
      expect hordeOf (← battle) > 8 },
  { name := "倒した数は、吹き飛んでいる間も数える"
    start := field #[thing .pebble 20 0, foe .slime 120 0]
    script := do
      hold [.walk .right] 1
      grip
      release
      waitFor "吹き飛ぶ" 40 fun w _ => w.phase.battle?.any fun b => b.bodies.any Body.isBlown
      expect (← battle).felled = 1
      wait 20
      expect !(← battle).bodies.any Body.isBlown
      expect (← battle).felled = 1 },
  { name := "10体倒すごとに、体力が1戻る"
    start := fieldOf (wounded (levelOf 4) 5) (#[thing .boulder 50 0] ++ (Array.range 10).map fun i => foe .slime (170 + 14 * i.fastFloat) 0)
    script := do
      hold [.walk .right] 1
      let before := (← battle).hero.health.now.val
      grip
      release
      wait 60
      expect (← battle).toppled = 10
      expect (← battle).hero.health.now.val = before + 1 },
  { name := "ドラゴンに投げ続けると、勝って記録が残る"
    start := field (#[foe .dragon 260 0] ++ (Array.range 10).map fun i => thing .tower (-60 + 2 * i.fastFloat) (12 * (i.fastFloat - 4.5))) (levelOf 5)
    script := do
      for _ in [0:200] do
        if (← world).phase matches .playing _ then
          grip
          faceDragon
          wait 6
      wait 60
      expect (← world).phase matches .over _
      expect ((← world).kept.records.of? land.mark).isSome },
  { name := "同時に足踏みされても、一体の分だけ受ける"
    start := field #[foe .golem 95 0, foe .golem (-95) 0, foe .golem 0 95, foe .golem 0 (-95)]
    script := do
      let before := (← battle).hero.health.now.val
      waitFor "揃って足踏みする" 200 fun _ cues => cues.any fun | .stomp places => places.size > 1 | _ => false
      expect (← battle).hero.health.now.val + Species.golem.bite = before },
  { name := "体力が無くなると負けて、題名へ戻る"
    start := field ((Array.range 6).map fun i => foe .golem (60 + i.fastFloat) 0)
    script := do
      waitFor "負ける" 1500 fun _ cues => cues.any (· matches .lost)
      ui [.accept] 1
      expect !((← world).phase matches .title _)
      wait 50
      ui [.accept] 1
      expect (← world).phase matches .title _ },
  { name := "配色は、戦いの途中でも変えられ、一回りすると戻る"
    start := field
    script := do
      for theme in [Theme.resurrect64, .sweetie16, .endesga32] do
        hold [.repaint] 1
        wait 1
        expect (← world).kept.theme = theme
      expect (← world).phase matches .playing _ }]

def suite : Suite World Cue := { step, laws, scenarios }

@[export test_scenario] def scenario [Tuning] (k : UInt32) : String := suite.run k
@[export test_broken] def broken [Tuning] (before after : World) (cues : Array Cue) : String := (suite.broken before after cues).getD ""
end Test
