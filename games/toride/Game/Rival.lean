import Game.Hand
namespace Game
open Igata

variable [Tuning]

def wantedWorkers : Nat := 7

def Army.wanted (a : @& Army names foes) (clock : Nat) : Kind :=
  if (a.refs fun u => !u.isSoldier).size < wantedWorkers then .worker
  else if clock / 400 % 3 = 0 then .soldier .bow else .soldier .sword

def Soldier.isGuarding (s : Soldier foes) : Bool := s.duty matches .guard _
def Troop.isGuarding (u : Troop foes) : Bool := match u.role with | .soldier s => s.isGuarding | .worker _ => false

def Battle.plot (b : Battle) : Battle :=
  let army := b.armies.theirs
  let army := match army.keep.forge with
    | .cold _ => (army.train (army.wanted b.clock)).getD army
    | .working _ => army
  let (rival, army) : Rival × Army _ _ := match b.rival with
    | .attacking a => (a.wait.any, army)
    | .gathering g =>
      let ready := army.refs (·.isGuarding)
      if ready.size < firstWave.nat + 2 * g.waves then (.gathering g, army)
      else (.attacking g.launch, army.send ready (.go { way := roadHome .mine, room := 30, manner := .fighting }))
  { b with rival, armies := { b.armies with theirs := army } }
end Game
