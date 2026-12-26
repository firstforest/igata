import Game.World
/-! 状態を文字にする。画面なしの確認で使う。 -/
namespace Game
printable World
@[export game_dump] def dump (w : World) : String := toString (repr w)
end Game
