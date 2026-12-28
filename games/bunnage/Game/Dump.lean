import Game.World
namespace Game
instance : Repr Terrain := ⟨fun t => reprPrec (((Igata.Spot.all : List Spot).filter fun s => t.tiles[s] = .dug).map fun s => (s.x.val, s.y.val))⟩
printable World
@[export game_dump] def dump (w : World) : String := toString (repr w)
end Game
