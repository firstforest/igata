import Game.World
import Game.Hand
import Game.Pictures
namespace Game
open Igata Draw

variable [Tuning]

def Side.troop : Side → Kind → Picture Look
  | .mine, .worker => myWorker | .mine, .soldier .sword => mySword | .mine, .soldier .bow => myBow
  | .theirs, .worker => theirWorker | .theirs, .soldier .sword => theirSword | .theirs, .soldier .bow => theirBow
def Side.keep : Side → Picture Look | .mine => myKeep | .theirs => theirKeep
def Side.arrow : Side → Picture Aim | .mine => myArrow | .theirs => theirArrow

def drawLooking (picture : Picture Look) (pos : Vec2) (flash : Option Color) : Draw Unit := picture.draw { pos, flash } { flash }

def towardRight (s : Spot) : Area :=
  let size : Vec2 := ⟨land.tileSize, land.tileSize⟩
  let joins := (s.beside 1 0).any fun right => land[right] = land[s]
  { corner := land.center s - size * (0.5 : Float), size := if joins then size + ⟨size.x, 0⟩ else size }

def sketchTuft (s : Spot) : Sketch Unit := do
  if (s.x.val * 7 + s.y.val * 13) % 11 = 0 then
    box (land.center s + ⟨(s.y.val * 5 % 17).fastFloat - 8, (s.x.val * 3 % 19).fastFloat - 9⟩) ⟨5, 3⟩ (leaf.fade 0.18) 1

inductive Layer | shade | side | top

def Ground.sketch (s : Spot) (layer : Layer) : Ground → Sketch Unit
  | .grass => match layer with
    | .shade => sketchTuft s
    | .side | .top => pure ()
  | .rock =>
    let a := towardRight s
    match layer with
    | .shade => box (a.center + ⟨0, 5⟩) (a.size + ⟨4, 4⟩) rockShadow 12
    | .side => box a.center (a.size + ⟨2, 2⟩) stoneSide 11
    | .top => box (a.center - ⟨0, 4⟩) (a.size - ⟨8, 14⟩) stone 9

def drawGround (seen : Area) : Draw Unit := do
  for layer in [Layer.shade, .side, .top] do land.draw seen fun s ground => freehand (ground.sketch s layer)

def drawShare (p : Vec2) (width share : Float) : Draw Unit := freehand do
  box p ⟨width, 5⟩ (ink.fade 0.7) 2
  rect (p - ⟨width / 2, 2.5⟩) ⟨width * share, 5⟩ (if share > 0.4 then leaf else gold) 2

def drawUnit (side : Side) (u : Troop foes) (lit chosen : Bool) : Draw Unit := do
  if chosen then freehand do circle u.pos 15 paper 2
  drawLooking (side.troop u.kind) u.pos (if lit then some paper else none)
  if let .worker (.hauling _) := u.role then nugget.draw { pos := u.pos + ⟨0, -11⟩ } {}
  if u.health.share < 1 then drawShare (u.pos + ⟨0, -19⟩) 22 u.health.share

def Forge.share : Forge → Option Float
  | .cold _ => none
  | .working w => some (1 - w.left.val.fastFloat / w.making.toil.val.fastFloat)

def drawKeep (side : Side) (keep : Keep) (shaken : Bool) : Draw Unit := do
  let p := keepPlace side
  drawLooking side.keep p (if shaken then some paper else none)
  drawShare (p + ⟨0, -56⟩) 90 keep.health.share
  if let some share := keep.forge.share then drawShare (p + ⟨0, 56⟩) 60 share

def drawShot (side : Side) (s : Shot foes) (goal : Vec2) : Draw Unit :=
  let dir := (goal - s.pos).unit
  side.arrow.draw { pos := s.pos, turn := dir.angle } { dir }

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
    for o in OreId.all do ore.draw { pos := o.place } {}
    let shaken (side : Side) : Bool := Id.run do
      for (hurt, _) in fx.shaken do if hurt = side then return true
      return false
    for side in [Side.mine, .theirs] do drawKeep side (b.armies.get side).keep (shaken side)
    for (d, age) in fx.dying do posed (collapse.during age .speedUp) d.pos do drawLooking (d.side.troop d.was) d.pos (some d.side.pale)
    let chosen := b.chosen.foldl (·.set · true) (.fill b.names.mine false)
    for r in b.chosen do
      if let some target := (b.armies.mine.units.get r).quarry then freehand do circle (b.armies.theirs.units.get target).pos 17 gold 2
    drawArmy .theirs b.armies.theirs b.armies.mine.units b.shots.theirs (fx.flash.theirs.lit b.names.theirs) (.fill _ false) camera
    drawArmy .mine b.armies.mine b.armies.theirs.units b.shots.mine (fx.flash.mine.lit b.names.mine) chosen camera
    for (p, age) in fx.orders do posed (gather.during age .slowDown) p do freehand do circle p 26 leaf 4
    if let .stretching s := b.desk.grip then
      if Vec2.dist s.start s.now > tapSize then
        let size : Vec2 := ⟨(s.now.x - s.start.x).abs, (s.now.y - s.start.y).abs⟩
        freehand do
          box (Vec2.mix s.start s.now 0.5) size (leaf.fade 0.12)
          box (Vec2.mix s.start s.now 0.5) size leaf 0 0 2

def mapScale : Float := 3.4 / land.tileSize
def mapSize : Vec2 := land.area.size * mapScale

def Ground.sketchOnMap (s : Spot) (onMap : Vec2 → Vec2) : Ground → Sketch Unit
  | .grass => pure ()
  | .rock => let a := towardRight s; box (onMap a.center) (a.size * mapScale) stone

def drawMap (b : Battle) (center : Vec2) : Draw Unit := do
  let onMap (p : Vec2) := center + (p - land.area.center) * mapScale
  freehand do box center mapSize mapGround 3
  land.draw land.area fun s ground => freehand (ground.sketchOnMap s onMap)
  freehand do
    for o in OreId.all do circle (onMap o.place) 1.6 gold
    for side in [Side.mine, .theirs] do
      box (onMap (keepPlace side)) ⟨8, 8⟩ side.color 2
      for u in (b.armies.get side).units do circle (onMap u.pos) 1.5 side.color
    let seen := (b.camera.shown window).overlap land.area
    box (onMap seen.center) (seen.size * mapScale) paper 1 0 1
end Game
