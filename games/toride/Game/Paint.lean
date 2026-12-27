import Game.World
import Game.Hand
namespace Game
open Igata Draw

variable [Tuning]

def ink : Color := 0x10161a
def paper : Color := 0xf4f1e8
def gold : Color := 0xffd166
def stone : Color := 0x6f7b80
def leaf : Color := 0x8fe388

def Side.color : Side → Color | .mine => mineColor | .theirs => theirsColor

def towardRight (s : Spot) : Area :=
  let size : Vec2 := ⟨land.tileSize, land.tileSize⟩
  let joins := (s.beside 1 0).any fun right => land[right] = land[s]
  { corner := land.center s - size * (0.5 : Float), size := if joins then size + ⟨size.x, 0⟩ else size }

def drawTuft (s : Spot) : Draw Unit := do
  if (s.x.val * 7 + s.y.val * 13) % 11 = 0 then
    box (land.center s + ⟨(s.y.val * 5 % 17).fastFloat - 8, (s.x.val * 3 % 19).fastFloat - 9⟩) ⟨5, 3⟩ (leaf.fade 0.18) 1

inductive Layer | shade | side | top

def Ground.draw (s : Spot) (layer : Layer) : Ground → Draw Unit
  | .grass => match layer with
    | .shade => drawTuft s
    | .side | .top => pure ()
  | .rock =>
    let a := towardRight s
    match layer with
    | .shade => box (a.center + ⟨0, 5⟩) (a.size + ⟨4, 4⟩) (Tuning.ground.mix ink 0.55) 12
    | .side => box a.center (a.size + ⟨2, 2⟩) (stone.mix ink 0.35) 11
    | .top => box (a.center - ⟨0, 4⟩) (a.size - ⟨8, 14⟩) stone 9

def drawGround (seen : Area) : Draw Unit := do
  for layer in [Layer.shade, .side, .top] do land.draw seen fun s ground => ground.draw s layer

def drawOre (o : OreId) : Draw Unit := do
  for (dx, dy, r) in [(-8.0, 5.0, 9.0), (8.0, 4.0, 10.0), (0.0, -6.0, 11.0)] do
    let p := o.place + ⟨dx, dy⟩
    polygon 6 (p + ⟨0, 2⟩) (r + 1) (ink.fade 0.5) 0.3
    polygon 6 p r gold 0.3

def drawShare (p : Vec2) (width share : Float) : Draw Unit := do
  box p ⟨width, 5⟩ (ink.fade 0.7) 2
  rect (p - ⟨width / 2, 2.5⟩) ⟨width * share, 5⟩ (if share > 0.4 then leaf else gold) 2

def drawBody (pos : Vec2) (kind : Kind) (tint : Color) : Draw Unit := do
  circle (pos + ⟨0, 4⟩) 10 (ink.fade 0.4)
  match kind with
  | .worker =>
    circle pos 8 tint
    circle pos 4 paper
  | .soldier .sword =>
    box pos ⟨19, 19⟩ tint 5
    segment (pos + ⟨-4, 4⟩) (pos + ⟨5, -5⟩) 3 paper
  | .soldier .bow =>
    polygon 3 pos 13 tint (-1.5708)
    circle (pos + ⟨0, 1⟩) 3 paper

def drawUnit (side : Side) (u : Troop foes) (lit chosen : Bool) : Draw Unit := do
  if chosen then circle u.pos 15 paper 2
  drawBody u.pos u.kind (if lit then paper else side.color)
  if let .worker (.hauling _) := u.role then polygon 6 (u.pos + ⟨0, -11⟩) 6 gold 0.3
  if u.health.share < 1 then drawShare (u.pos + ⟨0, -19⟩) 22 u.health.share

def Forge.share : Forge → Option Float
  | .cold _ => none
  | .working w => some (1 - w.left.val.fastFloat / w.making.toil.val.fastFloat)

def drawKeep (side : Side) (keep : Keep) (shaken : Bool) : Draw Unit := do
  let p := keepPlace side
  let tint := if shaken then paper else side.color
  box (p + ⟨0, 6⟩) ⟨84, 84⟩ (ink.fade 0.5) 12
  box p ⟨80, 80⟩ (tint.mix ink 0.45) 12
  for d in [⟨-30, -30⟩, ⟨30, -30⟩, ⟨-30, 30⟩, (⟨30, 30⟩ : Vec2)] do circle (p + d) 15 tint
  box p ⟨40, 40⟩ tint 8
  box p ⟨16, 22⟩ ink 6
  drawShare (p + ⟨0, -56⟩) 90 keep.health.share
  if let some share := keep.forge.share then drawShare (p + ⟨0, 56⟩) 60 share

def drawShot (side : Side) (s : Shot foes) (goal : Vec2) : Draw Unit :=
  segment (s.pos - (goal - s.pos).unit * (12 : Float)) s.pos 3 (side.color.mix paper 0.6)

def collapse : Change := .grow 1.2 0.3 ++ .fade 1 0
def gather : Change := .grow 1 0.25 ++ .fade 1 0

def drawArmy (side : Side) (army : @& Army own foes) (foeTroops : @& Crowd foes (Troop own)) (shots : @& Array (Shot foes)) (flash : @& Crowd own (Option (Fin n)))
    (chosen : @& Crowd own Bool) (camera : Camera) : Draw Unit := do
  army.units.forEach fun r u => do
    if camera.sees u.pos 24 then drawUnit side u (flash.get r).isSome (chosen.get r)
  for s in shots do drawShot side s (match s.mark with | .unit r => (foeTroops.get r).pos | .keep => keepPlace side.other)

def drawField (b : Battle) (fx : Effects) : Draw Unit := do
  let camera := b.camera
  through camera do
    drawGround camera.shown
    for o in OreId.all do drawOre o
    let shaken (side : Side) : Bool := Id.run do
      for (hurt, _) in fx.shaken do if hurt = side then return true
      return false
    for side in [Side.mine, .theirs] do drawKeep side (b.armies.get side).keep (shaken side)
    for (d, age) in fx.dying do posed (collapse.during age .speedUp) d.pos do drawBody d.pos d.was (d.side.color.mix paper 0.5)
    let chosen := b.chosen.foldl (·.set · true) (.fill b.names.mine false)
    for r in b.chosen do
      if let some target := (b.armies.mine.units.get r).quarry then circle (b.armies.theirs.units.get target).pos 17 gold 2
    drawArmy .theirs b.armies.theirs b.armies.mine.units b.shots.theirs (fx.flash.theirs.lit b.names.theirs) (.fill _ false) camera
    drawArmy .mine b.armies.mine b.armies.theirs.units b.shots.mine (fx.flash.mine.lit b.names.mine) chosen camera
    for (p, age) in fx.orders do posed (gather.during age .slowDown) p do circle p 26 leaf 4
    if let .stretching s := b.desk.grip then
      if Vec2.dist s.start s.now > tapSize then
        let size : Vec2 := ⟨(s.now.x - s.start.x).abs, (s.now.y - s.start.y).abs⟩
        box (Vec2.mix s.start s.now 0.5) size (leaf.fade 0.12)
        box (Vec2.mix s.start s.now 0.5) size leaf 0 0 2

def mapScale : Float := 3.4 / land.tileSize
def mapSize : Vec2 := land.area.size * mapScale

def Ground.drawOnMap (s : Spot) (onMap : Vec2 → Vec2) : Ground → Draw Unit
  | .grass => pure ()
  | .rock => let a := towardRight s; box (onMap a.center) (a.size * mapScale) stone

def drawMap (b : Battle) (center : Vec2) : Draw Unit := do
  let onMap (p : Vec2) := center + (p - land.area.center) * mapScale
  box center mapSize (Tuning.ground.mix ink 0.2) 3
  land.draw land.area fun s ground => ground.drawOnMap s onMap
  for o in OreId.all do circle (onMap o.place) 1.6 gold
  for side in [Side.mine, .theirs] do
    box (onMap (keepPlace side)) ⟨8, 8⟩ side.color 2
    for u in (b.armies.get side).units do circle (onMap u.pos) 1.5 side.color
  let seen := (b.camera.shown window).overlap land.area
  box (onMap seen.center) (seen.size * mapScale) paper 1 0 1
end Game
