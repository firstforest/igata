import Game.Phase
import Game.Actions
namespace Game
open Igata

variable [Tuning]

/-- 用事 -/
structure Errand (foes : Array Nat) where
  /-- 働き手の仕事 -/
  job : Job → Job
  /-- 兵の務め -/
  duty : Duty foes → Duty foes

def Errand.go (way : Way) (room : Float) (manner : Manner) : Errand foes :=
  { job := fun j => .walking (j.walk way room), duty := fun d => .march (d.order way room manner) }

def Troop.obey (u : Troop foes) (e : Errand foes) : Troop foes :=
  { u with role := match u.role with
    | .worker job => .worker (e.job job)
    | .soldier s => .soldier { s with duty := e.duty s.duty } }

def roomFor (many : Nat) : Float := 8 + 9 * many.fastFloat.sqrt

def oreAt (place : Vec2) : Option OreId := OreId.all.find? fun o => Vec2.dist o.place place < 30

def unitAt (units : @& Crowd names (Troop foes)) (place : Vec2) : Option (Ref names) :=
  units.minBy? fun u => let d := Vec2.dist u.pos place; if d < 22 then some d else none

def Army.send (a : Army names foes) (refs : @& Array (Ref names)) (e : Errand foes) : Army names foes :=
  { a with units := refs.foldl (fun units r => units.modify r (·.obey e)) a.units }

def Army.train (a : Army names foes) (kind : Kind) : Option (Army names foes) := do
  guard (kind.price ≤ a.gold)
  let forge ← match a.keep.forge with
    | .cold c => some (.working (c.begin kind))
    | .working w => if w.waiting.length < Forge.waitingMost then some (.working (w.enqueue kind)) else none
  return { a with gold := a.gold - kind.price, keep := { a.keep with forge } }

def Army.refs (a : @& Army names foes) (wanted : Troop foes → Bool) : Array (Ref names) :=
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
    let ore := oreAt place
    let way := match ore with | some ore => ore.road | none => .to place
    let foe := unitAt b.armies.theirs.units place
    let going : Errand b.names.theirs := .go way (roomFor b.chosen.size) b.desk.manner
    let e := { job := match ore with | some ore => fun j => .heading (j.mine ore) | none => going.job
               duty := match foe with | some foe => fun d => .chase (d.pursue foe) | none => going.duty }
    let goal := match foe with | some foe => (b.armies.theirs.units.get foe).pos | none => way.goal
    ({ b with armies := { b.armies with mine := b.armies.mine.send b.chosen e } }, #[.order goal])

def tapSize : Float := 10

def unitsBetween (a : @& Army names foes) (p q : Vec2) : Array (Ref names) :=
  let inside (u : Troop foes) := min p.x q.x ≤ u.pos.x && u.pos.x ≤ max p.x q.x && min p.y q.y ≤ u.pos.y && u.pos.y ≤ max p.y q.y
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
