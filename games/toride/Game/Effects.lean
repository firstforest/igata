import Game.Phase
namespace Game
open Igata

/-- 演出 -/
structure Effects where
  /-- 被弾の光 -/
  flash : Trail 6 Nat := .empty
  /-- 倒れていく駒 -/
  dying : Trail 24 Fallen := .empty
  /-- 命じた場所 -/
  orders : Trail 26 Vec2 := .empty
  /-- とりでへの傷 -/
  shaken : Trail 10 Side := .empty

def Cue.hurt : Cue → Array Nat | .wound names => names | _ => #[]
def Cue.died : Cue → Array Fallen | .fallen units => units | _ => #[]
def Cue.ordered : Cue → Array Vec2 | .order place => #[place] | _ => #[]
def Cue.hurtKeep : Cue → Array Side | .keepHurt side => #[side] | _ => #[]

def Effects.next (e : Effects) (cues : @& Array Cue) : Effects :=
  { flash := e.flash.next (cues.flatMap Cue.hurt), dying := e.dying.next (cues.flatMap Cue.died)
    orders := e.orders.next (cues.flatMap Cue.ordered), shaken := e.shaken.next (cues.flatMap Cue.hurtKeep) }
end Game
