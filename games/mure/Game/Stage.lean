import Game.World
namespace Game
open Igata

inductive Target (names : Array Nat)
  | foe (ref : Ref names)
  | hero

structure Scene (names : Array Nat) where
  clock : Nat
  hero : Hero
  foes : Crowd names Enemy.Alive
  nearBeforeMove : Grid names
  props : Props names
  landed : Array (Target names × Hit)
  bursts : Array Vec2
  fired : Bool
  cooldown : Nat
  nextName : Nat
  kills : Nat

structure Blows (names : Array Nat) where
  private mk ::
  foes : Crowd names Hit
  hero : Hit

structure Ledger (names : Array Nat) where
  private mk ::
  private blows : Blows names

def Ledger.blank (names : Array Nat) : Ledger names := ⟨⟨.fill names .none, .none⟩⟩
instance : Inhabited (Ledger names) := ⟨.blank names⟩

@[inline] def Ledger.hit (l : Ledger names) (target : Target names) (h : Hit) : Ledger names :=
  let ⟨foes, hero⟩ := l.blows
  match target with
  | .foe r => ⟨foes.modify r (·.join h), hero⟩
  | .hero => ⟨foes, hero.join h⟩

abbrev Attack (names : Array Nat) := @& Scene names → Ledger names → Ledger names

def Blows.gather [Listed α] [Std.Commutative Hit.join] [Std.Associative Hit.join] (scene : @& Scene names) (attack : α → Attack names) : Blows names :=
  ((Listed.all : Array α).foldl (fun ledger a => attack a scene ledger) (Ledger.blank names)).blows

@[inline] def Scene.everyoneNear [Inhabited β] (s : @& Scene names) (p : Vec2) (r : Float) (init : β) (f : β → Target names → Vec2 → β) : β :=
  let acc := s.nearBeforeMove.foldNear p r init fun acc ref q => f acc (.foe ref) q
  if Vec2.dist p s.hero.pos < r then f acc .hero s.hero.pos else acc

structure Toll (names : Array Nat) where
  foes : Crowd.Sifted names Enemy.Alive Enemy.Dying
  hero : Option Hero
  pops : Array Pop
end Game
