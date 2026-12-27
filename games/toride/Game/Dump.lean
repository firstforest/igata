import Game.World
namespace Game
printable World
@[export game_dump] def dump (w : World) : String := toString (repr w)
end Game
