import Game.Land
import Game.Traits
import Game.Actions
namespace Game
open Igata

/-- 攻め方 -/
inductive Blow
  /-- 突進 -/
  | dash
  /-- 足踏み -/
  | stomp
  /-- 炎 -/
  | breath
deriving DecidableEq

/-- 敵の考え -/
machine Mind (bodies : Array Nat) where
  /-- うろつく -/
  state Idle
  /-- 追う -/
  state Chase where
    /-- 次に攻めるまで -/
    calm : Nat
  /-- 石を蹴りに行く -/
  state Fetch has Timed where
    /-- 狙う石 -/
    stone : Ref bodies, lost => Chase { calm := 30 }
  /-- 構える -/
  state Windup has Timed where
    /-- 攻め方 -/
    blow : Blow
    /-- 向き -/
    aim : Vec2
  /-- 攻める -/
  state Attack has Timed where
    /-- 攻め方 -/
    blow : Blow
    /-- 向き -/
    aim : Vec2
  /-- 目を回す -/
  state Dazed has Timed
  /-- 現れる -/
  entry wake : Idle := {}
  /-- 投げられて目を回す -/
  entry stun (left : Pos) : Dazed := { left }
  /-- 気づく -/
  transition notice (_i : Idle) : Chase := { calm := 40 }
  /-- 間を計る -/
  transition wait (c : Chase) : Chase := { calm := c.calm - 1 }
  /-- 見失う -/
  transition lose (_c : Chase) : Idle := {}
  /-- 石を見つける -/
  transition spot (_c : Chase) (stone : Ref bodies) : Fetch := { stone, left := 120 }
  /-- 蹴った -/
  transition kick (_f : Fetch) : Chase := { calm := 150 }
  transition hurry (f : Fetch) : /-- 石へ急ぐ -/ Fetch | /-- 間に合わない -/ Chase :=
    match f.tick with
    | some f => .fetch f
    | none => .chase { calm := 60 }
  /-- あきらめる -/
  transition giveUp (_f : Fetch) : Chase := { calm := 60 }
  /-- 間合いに入った -/
  transition ready (_c : Chase) (blow : Blow) (aim : Vec2) (left : Pos) : Windup := { blow, aim, left }
  transition charge (w : Windup) (lasting : Pos) : /-- 力をためる -/ Windup | /-- 攻めかかる -/ Attack :=
    match w.tick with
    | some w => .windup w
    | none => .attack { blow := w.blow, aim := w.aim, left := lasting }
  transition press (a : Attack) : /-- 攻め続ける -/ Attack | /-- 攻め終わる -/ Dazed :=
    match a.tick with
    | some a => .attack a
    | none => .dazed { left := 50 }
  transition recover (d : Dazed) : /-- 目を回し続ける -/ Dazed | /-- 立ち直る -/ Chase :=
    match d.tick with
    | some d => .dazed d
    | none => .chase { calm := 50 }

def Mind.startled : Mind bodies → Mind bodies | .idle i => .chase i.notice | mind => mind

def Species.heft (s : Species) (h : Health) : Nat := if h.weak then max 1 (s.weight - 1) else s.weight

theorem Species.lighterWhenHurt (s : Species) (a b : Health) (same : a.max = b.max) (less : b.now.val ≤ a.now.val) : s.heft b ≤ s.heft a := by
  have : 1 ≤ s.weight := by cases s <;> decide
  have := congrArg Subtype.val same
  unfold heft; split <;> split <;> simp only [Health.weak] at * <;> omega

/-- 掴めた重さ -/
structure Load where
  /-- 重さ -/
  weight : Nat
  /-- 掴んだ時のレベル -/
  grip : Level
  /-- 重さがレベル以下 -/
  light : weight ≤ grip.val

/-- 手の中の物 -/
inductive Cargo
  /-- もがく敵 -/
  | foe (species : Species) (patience : Pos)
  /-- 物 -/
  | thing (thing : Thing)

def Cargo.kind : Cargo → Kind | .foe s _ => .foe s | .thing t => .thing t

/-- 飛び方 -/
inductive Flight
  /-- 投げた -/
  | thrown
  /-- 蹴られた -/
  | kicked
  /-- 倒れて吹き飛んだ -/
  | blown

/-- 壊れた跡 -/
structure Wreck has Located where
  /-- 種類 -/
  kind : Kind
  /-- 出どころ -/
  origin : Origin

def fallenFoes (wrecks : Array Wreck) : Nat := wrecks.countP (·.kind matches .foe _)

/-- 体 -/
machine Body (bodies : Array Nat) where
  /-- 歩いている -/
  state Prowling has Located, Living, Pushable where
    /-- 種類 -/
    species : Species
    /-- 考え -/
    mind : Mind bodies
    /-- 出どころ -/
    origin : Origin
  /-- 置いてある -/
  state Lying has Located, Living where
    /-- 種類 -/
    thing : Thing
    /-- 出どころ -/
    origin : Origin
  /-- 持たれている -/
  state Held has Living where
    /-- 中身 -/
    cargo : Cargo
    /-- 掴めた重さ -/
    load : Load
    /-- 離すと投げる操作 -/
    trigger : Trigger
    /-- 出どころ -/
    origin : Origin
  /-- 飛んでいる -/
  state Flying has Located, Living, Timed where
    /-- 種類 -/
    kind : Kind
    /-- 飛び方 -/
    flight : Flight
    /-- 勢い -/
    speed : Vec2
    /-- 重さ -/
    weight : Nat
    /-- 一緒に投げた技 -/
    combo : Option Combo
    /-- 当たった相手 -/
    struck : Array (Ref bodies), lost => forget
    /-- 出どころ -/
    origin : Origin
  /-- 壊れた -/
  state Broken where
    /-- 跡 -/
    wreck : Wreck
  /-- 敵が現れる -/
  entry spawn (pos : Vec2) (species : Species) (origin : Origin) : Prowling :=
    { pos, species, origin, health := .full species.health, mind := .idle .wake, drift := .zero }
  /-- 物が生える -/
  entry grow (pos : Vec2) (thing : Thing) (origin : Origin) : Lying :=
    { pos, thing, origin, health := .full thing.toughness }
  /-- 壁が引き抜かれる -/
  entry uproot (trigger : Trigger) (grip : Level) (light : Thing.wall.weight ≤ grip.val) : Held :=
    { cargo := .thing .wall, health := .full Thing.wall.toughness, origin := .loose, load := ⟨Thing.wall.weight, grip, light⟩, trigger }
  /-- 考えて歩く -/
  transition walk (p : Prowling) (mind : Mind bodies) (pos : Vec2) : Prowling := { p with mind, pos }
  transition suffer (p : Prowling) (hit : Hit) : /-- 傷に耐える -/ Prowling | /-- 倒れて吹き飛ぶ -/ Flying | /-- その場で倒れる -/ Broken :=
    match withstand p hit with
    | some p => .prowling { p with mind := if hit.power > 0 then p.mind.startled else p.mind }
    | none => if p.species = .dragon then .broken { wreck := { pos := p.pos, kind := .foe p.species, origin := p.origin } } else .flying {
        pos := p.pos, kind := .foe p.species, health := .full 3, origin := p.origin, flight := .blown
        speed := hit.push.vec.unit * (min 13 (max 6 hit.push.vec.len)), weight := p.species.weight, combo := none, struck := #[], left := 14 }
  /-- 敵が掴まれる -/
  transition seize (p : Prowling) (trigger : Trigger) (grip : Level) (light : p.species.heft p.health ≤ grip.val) : Held drops pos, drift, mind :=
    { cargo := .foe p.species (.add 1 (p.species.patience + 60 * (grip.val - p.species.heft p.health)))
      health := p.health, origin := p.origin, load := ⟨p.species.heft p.health, grip, light⟩, trigger }
  /-- 物が持ち上がる -/
  transition lift (l : Lying) (trigger : Trigger) (grip : Level) (light : l.thing.weight ≤ grip.val) : Held drops pos :=
    { cargo := .thing l.thing, health := l.health, origin := l.origin, load := ⟨l.thing.weight, grip, light⟩, trigger }
  /-- 蹴られる -/
  transition kick (l : Lying) (speed : Vec2) : Flying :=
    { pos := l.pos, kind := .thing l.thing, health := l.health, origin := l.origin, flight := .kicked, speed, weight := l.thing.weight, combo := none, struck := #[], left := 60 }
  /-- 誘爆する -/
  transition shatter (l : Lying) : Broken drops health := { wreck := { pos := l.pos, kind := .thing l.thing, origin := l.origin } }
  transition struggle (h : Held) (hero : Vec2) : /-- 持たれ続ける -/ Held | /-- 抜け出す -/ Prowling :=
    match h.cargo with
    | .thing _ => .held h
    | .foe species patience => match patience.pred? with
      | some patience => .held { h with cargo := .foe species patience }
      | none => .prowling { pos := hero, species, health := h.health, origin := h.origin, mind := .chase (Mind.Idle.notice .wake), drift := .zero }
  /-- 投げられる -/
  transition throw (h : Held) (combo : Option Combo) (pos speed : Vec2) (left : Pos) : Flying drops trigger :=
    { pos, kind := h.cargo.kind, health := h.health, origin := h.origin, flight := .thrown, speed, weight := h.load.weight, combo, struck := #[], left }
  transition soar (f : Flying) (left : Pos) (pos speed : Vec2) (struck : Array (Ref bodies)) (wear : Nat) : /-- 飛び続ける -/ Flying | /-- 当たって砕ける -/ Broken :=
    match f.endure wear with
    | some f => .flying { f with left, pos, speed, struck := f.struck ++ struck }
    | none => .broken { wreck := { pos, kind := f.kind, origin := f.origin } }
  transition land (f : Flying) (pain : Nat) : /-- 敵が落ちる -/ Prowling | /-- 物が落ちる -/ Lying | /-- 落ちて壊れる -/ Broken :=
    match f.endure pain with
    | none => .broken { wreck := { pos := f.pos, kind := f.kind, origin := f.origin } }
    | some f => match f.kind with
      | .foe species => .prowling { pos := f.pos, species, health := f.health, origin := f.origin, mind := .dazed (.stun 45), drift := .zero }
      | .thing thing => .lying { pos := f.pos, thing, health := f.health, origin := f.origin }

def Body.held? : Body bodies → Option (Body.Held bodies) | .held h => some h | _ => none
def Body.Flying.route (f : Body.Flying bodies) : Route := (f.combo.map (·.route f.kind.route)).getD f.kind.route
def Body.isBlown : Body bodies → Bool | .flying f => (f.flight matches .blown) | _ => false
def Body.origin : Body bodies → Origin
  | .prowling p => p.origin | .lying l => l.origin | .held h => h.origin | .flying f => f.origin | .broken b => b.wreck.origin
def Body.seed (body : Body bodies) : Option SeedId := body.origin.seed?

/-- 置く体 -/
structure Plant has Located where
  /-- 種類 -/
  kind : Kind
  /-- 出どころ -/
  origin : Origin := .loose

def Plant.body (p : Plant) : Body bodies :=
  match p.kind with
  | .foe species => .prowling (.spawn p.pos species p.origin)
  | .thing thing => .lying (.grow p.pos thing p.origin)

def SeedId.plant (id : SeedId) : Plant := { pos := land.tiles.center id.seed.spot, kind := id.seed.kind, origin := .seed id }
end Game
