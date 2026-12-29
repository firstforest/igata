import Game.Hand
namespace Game
open Igata

variable [Tuning]

/-- 敵から見える物 -/
structure Sight (names : Array Nat) where
  clock : Nat
  hero : Hero
  bodies : Crowd names (Body names)
  ground : Ground names

def Sight.stoneFor (s : @& Sight names) (p : Body.Prowling names) : Option (Ref names) :=
  let stones := (s.ground.around 170 p.pos).filter fun x => !x.isFoe && x.weight ≤ 2 && !x.isBarrel && !x.gate
  (Ground.nearestBy stones p.pos).map (·.body)

def Sight.blowOf (s : @& Sight names) (species : Species) (distance : Float) : Option (Blow × Pos) :=
  match species with
  | .slime | .goblin => none
  | .orc => if distance < 210 then some (.dash, 36) else none
  | .golem => if distance < 105 then some (.stomp, 44) else none
  | .dragon =>
    if distance < 125 then some (.stomp, 40)
    else if distance < 250 && s.clock / 240 % 2 = 0 then some (.breath, 40)
    else if distance < 360 then some (.dash, 40) else none

def Blow.lasting : Blow → Pos | .dash => 26 | .stomp => 16 | .breath => 60

def Sight.kicked (s : @& Sight names) (p : Body.Prowling names) : Option (Ref names) :=
  match p.mind with
  | .fetch f => match s.bodies.get f.stone with
    | .lying l => if Vec2.dist p.pos s.hero.pos ≥ 60 && Vec2.dist p.pos l.pos < p.species.radius + l.thing.radius + 7 then some f.stone else none
    | _ => none
  | _ => none

def Body.Prowling.sight (p : Body.Prowling names) : Float := if p.origin.isHorde then 1200 else p.species.sight

def Sight.awaitsTurn (s : @& Sight names) (r : Ref names) (p : Body.Prowling names) : Bool :=
  p.origin.isHorde && (s.clock / 60 + r.name) % 8 ≠ 0

def Sight.think (s : @& Sight names) (r : Ref names) (p : Body.Prowling names) : Mind names :=
  let gap := Vec2.dist p.pos s.hero.pos
  let aim := (s.hero.pos - p.pos).unit
  match p.mind with
  | .idle i => if gap < p.sight then .chase i.notice else .idle i
  | .chase c =>
    if gap > p.sight * 1.7 then .idle c.lose
    else if c.calm > 0 then .chase c.wait
    else if s.awaitsTurn r p then .chase c
    else match s.blowOf p.species gap with
      | some (blow, left) => .windup (c.ready blow aim left)
      | none => if p.species = .goblin && gap > 90 then
          match s.stoneFor p with | some stone => .fetch (c.spot stone) | none => .chase c
        else .chase c
  | .fetch f => if (s.kicked p).isSome then .chase f.kick else match s.bodies.get f.stone with
    | .lying l => if gap < 60 || Vec2.dist p.pos l.pos > 260 then .chase f.giveUp else f.hurry.any
    | _ => .chase f.giveUp
  | .windup w => (w.charge w.blow.lasting).any
  | .attack a => a.press.any
  | .dazed d => d.recover.any

def Sight.stride (s : @& Sight names) (r : Ref names) (p : Body.Prowling names) : Vec2 :=
  let gap := Vec2.dist p.pos s.hero.pos
  let to := (s.hero.pos - p.pos).unit
  let pace := p.species.pace * foeSpeed.val
  match p.mind with
  | .idle _ =>
    let turn := s.clock / 130 + r.name * 3
    if turn % 2 = 0 then .zero else Vec2.polar (pace * 0.35) (turn.fastFloat * 1.9)
  | .chase _ =>
    if gap < p.species.radius + s.hero.level.radius then .zero else
      let side : Vec2 := if p.species = .goblin && gap > 80 then Vec2.mk (-to.y) to.x * (if r.name % 2 = 0 then 0.8 else -0.8) else .zero
      (to + side).unit * pace
  | .fetch f => match s.bodies.get f.stone with
    | .lying l => (l.pos - p.pos).unit * pace
    | _ => .zero
  | .windup w => if w.blow = .dash then w.aim * (-0.4 : Float) else .zero
  | .attack a => if a.blow = .dash then a.aim * (if p.species = .dragon then 7.5 else 6.2) else .zero
  | .dazed _ => .zero

def Ground.clear (ground : @& Ground bodies) (radius : Float) (before after : Vec2) : Vec2 :=
  let blockers := (ground.around radius after).filter (·.kind.blocks)
  ground.terrain.stayingOut radius before (blockers.foldl (fun p s => pushOut p s.pos (radius + s.radius)) after)

def Ground.shoulder (ground : @& Ground bodies) (self : Ref bodies) (p : Body.Prowling bodies) : Vec2 :=
  let others := (ground.around p.species.radius p.pos).filter fun s => s.isFoe && s.body != self
  others.foldl (init := .zero) fun sum s =>
    let away := p.pos - s.pos
    let away := if away.len2 < 0.01 then Vec2.polar 1 self.name.fastFloat else away.unit
    sum + away * (p.species.radius + s.radius - Vec2.dist p.pos s.pos)

/-- 1つの体が動いた結果 -/
structure Moved (names : Array Nat) where
  body : Body names
  landed : Array (Target names × Hit) := #[]
  stomp : Option Blast := none
  flame : Option Flame := none
  thud : Option Landing := none
  coming : Option Blast := none
  slipped : Bool := false

def Sight.prowl (s : @& Sight names) (r : Ref names) (p : Body.Prowling names) : Moved names :=
  let after := p.pos + s.stride r p + p.carried + s.ground.shoulder r p * push.val
  let stomp : Option Blast := match p.mind with
    | .windup w => if w.blow = .stomp && w.left.val = 1 then some { pos := p.pos, reach := p.species.stompReach, power := p.species.bite } else none
    | _ => none
  let flame : Option Flame := match p.mind with
    | .attack a => if a.blow = .breath then some { pos := p.pos + a.aim * p.species.radius, aim := a.aim } else none
    | _ => none
  let pos := if p.species.flies then s.ground.terrain.stayingOut p.species.radius p.pos after else s.ground.clear p.species.radius p.pos after
  { body := .prowling (p.walk (s.think r p) pos), stomp, flame }

def Body.Flying.wearOn (f : Body.Flying names) (thrower : Level) (s : Stander names) : Nat :=
  match f.flight, f.kind with
  | .blown, _ => 1
  | _, .foe _ => match f.route with | .bounces => s.weight | .straight | .rolls | .returns | .circles => 2 * s.weight
  | _, .thing _ => if s.weight < thrower.val || thrower.next?.isNone then s.weight else 2 * s.weight

def Kind.sweep : Kind → Float
  | .thing .tree => 64
  | .thing .branch => 30
  | .thing .hut => 60
  | .thing .tower => 52
  | .thing .wall => 58
  | kind => kind.radius + 10

def Body.Flying.blow (f : Body.Flying names) (way : Vec2) : Hit :=
  let force := match f.kind with | .thing .rock => 15 | _ => 5 + 2 * f.weight.fastFloat
  match f.flight with
  | .blown => { power := powerOf f.weight / 2, push := .of (way.unit * (8 : Float)) }
  | _ => { power := powerOf f.weight, push := .of (way.unit * force) }

def tooTallFor (f : Body.Flying names) (at_ : Vec2) (s : Stander names) : Bool :=
  !s.isFoe && s.weight ≥ 3 && s.weight > f.weight && (s.pos - at_).x * f.speed.x + (s.pos - at_).y * f.speed.y > 0

def Body.Flying.crash (f : Body.Flying names) (pos : Vec2) (body : Body names) : Moved names :=
  { body, thud := if f.flight matches .blown then none else some { pos, size := f.kind.radius }
    coming := match f.flight, f.kind with
      | .thrown, .thing .tower => some { pos, reach := 120, power := 32 }
      | _, _ => none }

def Body.Flying.settle (f : Body.Flying names) (caught : Bool := false) : Moved names :=
  let pain := match f.flight, f.kind with
    | .kicked, _ => 0
    | .blown, _ => f.health.now.val
    | .thrown, .foe _ => powerOf f.weight / 4
    | .thrown, .thing t => if caught then 0 else t.landingWear
  f.crash f.pos (f.land pain).any

/-- 当たった分 -/
structure Clash (names : Array Nat) where
  struck : Array (Ref names) := #[]
  wear : Nat := 0

def Body.Flying.clash (f : Body.Flying names) (thrower : Level) (met : Array (Stander names)) : Clash names :=
  met.foldl (init := {}) fun c s => if c.wear < f.health.now.val then { struck := c.struck.push s.body, wear := c.wear + f.wearOn thrower s } else c

def Hero.handOver (h : Hero) (kind : Kind) (p : Vec2) : Vec2 :=
  let room := h.level.radius + kind.radius + 1
  if kind.blocks && Vec2.dist p h.pos < room then h.pos + h.toward p * room else p

def Body.Flying.turning (f : Body.Flying names) : Bool := (f.route matches .returns) && f.left.val ≤ 76

def Body.Flying.caughtBy (f : Body.Flying names) (hero : Hero) : Bool :=
  f.turning && Vec2.dist f.pos hero.pos < hero.level.radius + f.kind.radius + 4

def homeward (speed to : Vec2) : Vec2 :=
  let gap := atan2 (speed.x * to.y - speed.y * to.x) (speed.x * to.x + speed.y * to.y)
  speed.turned (max (-0.14) (min 0.14 gap))
where atan2 := Float.atan2

def Terrain.cliffPush (t : @& Terrain) (pos speed : Vec2) : Vec2 :=
  let push : Vec2 := ⟨if t.isCliffAt (pos + ⟨speed.x, 0⟩) then -speed.x else 0, if t.isCliffAt (pos + ⟨0, speed.y⟩) then -speed.y else 0⟩
  if push.len2 > 0 then push else speed * (-1 : Float)

def bouncedOff (push speed : Vec2) : Vec2 :=
  let out := push.unit
  let into := speed.x * out.x + speed.y * out.y
  if into < 0 then speed - out * (2 * into) else speed

def Sight.standsClear (s : @& Sight names) (f : Body.Flying names) (p : Vec2) : Bool :=
  !s.ground.terrain.isCliffAt p && !(s.ground.around 6 p).any fun x => !x.isFoe && x.weight ≥ 3 && x.weight > f.weight

def Sight.clearWay (s : @& Sight names) (f : Body.Flying names) (start goal : Vec2) : Bool :=
  let steps := (Vec2.dist start goal / 24).ceil.toUInt64.toNat
  (List.range steps).all fun k => s.standsClear f (Vec2.mix start goal (k.fastFloat / steps.fastFloat))

def Sight.aroundHero (s : @& Sight names) (f : Body.Flying names) : Vec2 :=
  let last := match f.combo with | some (.whirl angle) => angle | some .bomb | some .bounce | some .boomerang | some .swift | some .twin | none => 0
  let out := Vec2.polar (s.hero.level.radius + 74) (last - whirlTurn * f.left.val.fastFloat)
  let free (way : Vec2) : Bool :=
    let p := s.hero.pos + way
    s.clearWay f p s.hero.pos && Vec2.dist p (s.ground.terrain.outOfCliffs (min f.kind.radius 20) p) < 4
  let shrunk := [1, 0.8, 0.6, 0.4, 0.2].map fun (share : Float) => out * share
  let alongWall : List Vec2 := [⟨0, out.y⟩, ⟨out.x, 0⟩]
  s.hero.pos + (shrunk ++ alongWall).foldl (init := Vec2.zero) fun best way => if way.len > best.len && free way then way else best

def Sight.steer (s : @& Sight names) (f : Body.Flying names) (pos push : Vec2) (struck : Array (Ref names)) : Option Vec2 :=
  match f.route with
  | .straight => some f.speed
  | .rolls => some (if f.left.val ≤ Route.rolls.extraTime then f.speed * (0.97 : Float) else f.speed)
  | .returns => some (if f.turning then homeward f.speed (s.hero.pos - pos) else f.speed)
  | .bounces =>
    let onward := bouncedOff push f.speed
    if struck.isEmpty then some onward else
      let fresh := (s.ground.around 240 pos).filter fun x => x.isFoe && !f.struck.contains x.body && !struck.contains x.body && s.clearWay f pos x.pos
      match Ground.nearestBy fresh pos with
      | some next => some ((next.pos - pos).unit * f.speed.len)
      | none => some onward
  | .circles =>
    let glideTo (goal : Vec2) : Vec2 := (goal - pos).unit * min 30 (Vec2.dist goal pos)
    [glideTo (s.aroundHero f), glideTo s.hero.pos].find? fun glide => s.standsClear f (pos + glide * (0.5 : Float)) && s.standsClear f (pos + glide)

def Sight.soar (s : @& Sight names) (f : Body.Flying names) : Moved names :=
  let ahead := f.pos + f.speed
  let blocked := s.ground.terrain.isCliffAt ahead || (s.ground.around 6 ahead).any (tooTallFor f ahead)
  let pos := if blocked then f.pos else s.ground.terrain.stayingOut (min f.kind.radius 20) f.pos ahead
  let onward (speed : Vec2) (clash : Clash names) (stops : Bool) : Moved names :=
    match f.soar (f.left.pred?.getD f.left) pos speed clash.struck clash.wear with
    | .broken b => f.crash pos (.broken b)
    | .flying f' =>
      let caught := f.caughtBy s.hero
      if stops || f.left.pred?.isNone then (if caught then f'.moveTo (s.ground.terrain.stayingOut 1 pos (s.hero.handOver f.kind pos)) else f').settle caught else { body := .flying f' }
  let met := (s.ground.around f.kind.sweep pos).filter fun x => x.feels && !f.struck.contains x.body
  match f.flight with
  | .kicked =>
    let struck := Vec2.dist pos s.hero.pos < f.kind.radius + s.hero.level.radius
    { onward f.speed {} (struck || blocked) with
      landed := if struck then #[(.hero, { power := f.weight, push := .of (f.speed.unit * (4 : Float)) })] else #[] }
  | .blown =>
    let clash := f.clash s.hero.level met
    { onward f.speed clash blocked with landed := clash.struck.map fun r => (Target.body r, f.blow f.speed) }
  | .thrown =>
    let push := if s.ground.terrain.isCliffAt ahead then s.ground.terrain.cliffPush f.pos f.speed else pos - ahead
    let stuck := blocked || Vec2.dist pos f.pos < f.speed.len * 0.5
    let (clash, stops) := match f.route with
      | .straight => (f.clash s.hero.level met, blocked)
      | .rolls => (f.clash s.hero.level met, stuck)
      | .returns => (f.clash s.hero.level met, stuck || f.caughtBy s.hero)
      | .bounces => (f.clash s.hero.level (met.extract 0 1), false)
      | .circles => (f.clash s.hero.level met, false)
    let steered := s.steer f pos push clash.struck
    let moved := onward (steered.getD f.speed) clash (stops || steered.isNone)
    let burst : Option Blast := if (f.combo matches some .bomb) && f.kind ≠ .thing .barrel && !clash.struck.isEmpty then some { pos, reach := 80, power := 16 } else none
    { moved with coming := moved.coming <|> burst, landed := (met.filter fun x => clash.struck.contains x.body).map fun x => (Target.body x.body, f.blow (if f.route matches .circles then s.hero.toward x.pos else f.speed)) }

/-- 投げた時の道すじ -/
structure Course where
  /-- 通る所 -/
  path : Array Vec2
  /-- 落ちる所 -/
  goal : Vec2
  /-- 落ちた時の半径 -/
  radius : Float
  /-- 壊れるか -/
  breaks : Bool

def Course.shown (route : Route) : Nat := if route matches .circles then 37 else 200

def Sight.course (s : @& Sight names) (f : Body.Flying names) : Course :=
  go f.left.val f #[]
where
  go : Nat → Body.Flying names → Array Vec2 → Course
    | 0, f, path => { path, goal := path.back?.getD f.pos, radius := f.kind.radius, breaks := false }
    | n + 1, f, path =>
      let full := path.size ≥ Course.shown f.route
      match s.soar f with
      | { body := .flying f, .. } => go n f (if full then path else path.push f.pos)
      | { body, thud, .. } => { path, goal := (if full then path.back? else thud.map (·.pos)).getD f.pos, radius := f.kind.radius, breaks := body matches .broken _ }

def Battle.foresee (b : @& Battle) : Array Course :=
  let ground := b.ground
  let sight : Sight b.names := { clock := b.clock, hero := b.hero, bodies := b.bodies, ground }
  ((Hands.within b.bodies).launch b.terrain b.hero (b.aiming.direction b.camera ground b.hero)).map fun l => sight.course l.flying

def Terrain.besideHero (t : @& Terrain) (hero : Hero) (kind : Kind) : Vec2 :=
  let step : Vec2 := hero.facing * ((hero.level.radius + kind.radius + 14) / 8)
  let rec go : Nat → Vec2 → Vec2
    | 0, p => p
    | n + 1, p => if t.isCliffAt (p + step) then p else go n (p + step)
  go 8 hero.pos

def Sight.moveBody (s : @& Sight names) (kicked : Array (Ref names)) (r : Ref names) : Body names → Moved names
  | .prowling p => s.prowl r p
  | .flying f => s.soar f
  | .held h => match h.struggle (s.ground.terrain.stayingOut h.cargo.kind.radius s.hero.pos (s.ground.terrain.besideHero s.hero h.cargo.kind)) with
    | .held h => { body := .held h }
    | .prowling p => { body := .prowling p, slipped := true }
  | .lying l => if kicked.contains r then { body := .flying (l.kick ((s.hero.pos - l.pos).unit * (6.5 : Float))) } else { body := .lying l }
  | .broken b => { body := .broken b }

/-- 動く -/
stage move (b : @& Battle) (ground : Ground b.names) (h : Handled b.names) : Scene b.names :=
  let hero := h.hero
  let hero := hero.moveTo (ground.clear hero.level.radius hero.pos (hero.pos + h.step + hero.carried))
  let sight : Sight b.names := { clock := b.clock, hero, bodies := h.bodies, ground }
  let kicked := h.bodies.filterMap fun | .prowling p => sight.kicked p | _ => none
  let moved := h.bodies.mapRef (sight.moveBody kicked)
  { hero, ground, bodies := moved.map (·.body), blasts := b.blasts, gust := h.gust
    landed := (moved.filterMap fun m => if m.landed.isEmpty then none else some m.landed).flatten
    stomps := moved.filterMap (·.stomp), flames := moved.filterMap (·.flame), thuds := moved.filterMap (·.thud), coming := moved.filterMap (·.coming)
    slipped := moved.any (·.slipped), kicked := !kicked.isEmpty }
end Game
