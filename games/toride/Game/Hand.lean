import Game.Phase
import Game.Actions
namespace Game
open Igata

variable [Tuning]

/-- 用事 -/
structure Errand where
  /-- 道 -/
  way : Way
  /-- 着いたとみなす近さ -/
  room : Float
  /-- 進み方 -/
  manner : Manner
  /-- 掘る鉱石 -/
  ore : Option OreId

def Troop.obey (u : Troop) (e : Errand) : Troop :=
  { u with role := match u.role, e.ore with
    | .worker _, some ore => .worker (.heading (.mine ore))
    | .worker _, none => .worker (.walking (.walk e.way e.room))
    | .soldier s, _ => .soldier { s with duty := .march (.order e.way e.room e.manner) } }

def Errand.at (place : Vec2) (many : Nat) (manner : Manner) : Errand :=
  let room := 8 + 9 * many.fastFloat.sqrt
  match OreId.all.find? (fun o => Vec2.dist o.place place < 30) with
  | some ore => { way := ore.road, room, manner, ore := some ore }
  | none => { way := .to place, room, manner, ore := none }

def Army.send (a : Army names) (refs : @& Array (Ref names)) (e : Errand) : Army names :=
  { a with units := refs.foldl (fun units r => units.modify r (·.obey e)) a.units }

def Army.train (a : Army names) (kind : Kind) : Option (Army names) := do
  guard (kind.price ≤ a.gold)
  let forge ← match a.keep.forge with
    | .cold c => some (.working (c.begin kind))
    | .working w => if w.waiting.length < Forge.waitingMost then some (.working (w.enqueue kind)) else none
  return { a with gold := a.gold - kind.price, keep := { a.keep with forge } }

def Army.refs (a : @& Army names) (wanted : Troop → Bool) : Array (Ref names) :=
  a.units.foldRef #[] fun refs r u => if wanted u then refs.push r else refs

/-- 手元の画面でできること -/
inductive DeskAct
  | train (kind : Kind)
  | everyone
  | manner
  | letGo
  | look (place : Vec2)

def deskHeight : Float := 104

def Battle.camera (b : Battle) : Camera :=
  { focus := b.desk.eye, zoom }

def window : Area := { corner := .zero, size := ⟨Draw.screenW, Draw.screenH - deskHeight⟩ }

def land : Area := { corner := .zero, size := landSize }

def onLand (c : Camera) : Camera := c.within land window

def Battle.lookAt (b : Battle) (place : Vec2) : Battle :=
  { b with desk := { b.desk with eye := (onLand { focus := place, zoom }).focus } }

def Manner.flip : Manner → Manner | .fighting => .hurrying | .hurrying => .fighting

def Battle.order (b : Battle) (place : Vec2) : Battle × Array Cue :=
  if b.chosen.isEmpty then (b, #[]) else
    let e := Errand.at place b.chosen.size b.desk.manner
    ({ b with armies := { b.armies with mine := b.armies.mine.send b.chosen e } }, #[.order e.way.goal])

def tapSize : Float := 10

def unitAt (units : @& Crowd names Troop) (place : Vec2) : Option (Ref names) :=
  units.minBy? fun u => let d := Vec2.dist u.pos place; if d < 22 then some d else none

def unitsBetween (a : @& Army names) (p q : Vec2) : Array (Ref names) :=
  let inside (u : Troop) := min p.x q.x ≤ u.pos.x && u.pos.x ≤ max p.x q.x && min p.y q.y ≤ u.pos.y && u.pos.y ≤ max p.y q.y
  let soldiers := a.refs fun u => u.isSoldier && inside u
  if soldiers.isEmpty then a.refs inside else soldiers

def Battle.letGoAt (b : Battle) (s : Grip.Stretching) : Battle × Array Cue :=
  let b := { b with desk := { b.desk with grip := .loose s.release } }
  if Vec2.dist s.start s.now > tapSize then
    let chosen := unitsBetween b.armies.mine s.start s.now
    ({ b with chosen }, if chosen.isEmpty then #[] else #[.choose])
  else match unitAt b.armies.mine.units s.now with
    | some r => ({ b with chosen := #[r] }, #[.choose])
    | none => b.order s.now

def Battle.handle (b : Battle) (action : Action) : Battle × Array Cue :=
  let b := if action.pan.len2 > 0 then b.lookAt (b.desk.eye + action.pan * panSpeed.val) else b
  let inWorld := b.camera.toWorld
  let (b, cues) := match b.desk.grip, action.select with
    | .loose l, some (.began place) => ({ b with desk := { b.desk with grip := .stretching (l.press (inWorld place)) } }, #[])
    | .loose _, _ => (b, #[])
    | .stretching s, some (.began place) | .stretching s, some (.going place) =>
      ({ b with desk := { b.desk with grip := .stretching (s.stretch (inWorld place)) } }, #[])
    | .stretching s, none => b.letGoAt s
  match action.order with
  | some (.began place) => let (b, more) := b.order (inWorld place); (b, cues ++ more)
  | _ => (b, cues)

def Battle.press (b : Battle) : DeskAct → Battle × Array Cue
  | .train kind => match b.armies.mine.train kind with
    | some mine => ({ b with armies := { b.armies with mine } }, #[.queued])
    | none => (b, #[.refused])
  | .everyone => ({ b with chosen := b.armies.mine.refs (·.isSoldier) }, #[.choose])
  | .manner => ({ b with desk := { b.desk with manner := b.desk.manner.flip } }, #[.choose])
  | .letGo => ({ b with chosen := #[] }, #[])
  | .look place => (b.lookAt place, #[])
end Game
