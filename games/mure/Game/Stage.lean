import Game.Phase
namespace Game
open Igata

inductive Target (names : Array Nat)
  /-- 敵 -/
  | foe (ref : Ref names)
  /-- 主人公 -/
  | hero

instance : Coe (Ref names) (Target names) := ⟨.foe⟩

/-- 動いた後の様子 -/
structure Scene (names : Array Nat) where
  /-- 経過ステップ -/
  clock : Nat
  /-- 主人公 -/
  hero : Hero
  /-- 生きている敵 -/
  foes : Crowd names Enemy.Alive
  /-- 動く前の敵の位置 -/
  foesBeforeMove : Grid names
  /-- 場の物 -/
  props : Props names
  /-- 着弾 -/
  landed : Array (Target names × Hit)
  /-- 爆発 -/
  bursts : Array Vec2
  /-- 撃ったか -/
  fired : Bool
  /-- 次に撃つまで -/
  cooldown : Nat
  /-- 次の通し番号 -/
  nextName : Nat
  /-- 倒した数 -/
  kills : Nat

structure Blows (names : Array Nat) where
  private mk ::
  foes : Crowd names Hit
  hero : Hit

@[inline] def Blows.add (b : Blows names) : Target names × Hit → Blows names
  | (.foe r, h) => { b with foes := b.foes.modify r (·.join h) }
  | (.hero, h) => { b with hero := b.hero.join h }

theorem Hit.join_right_comm (a b c : Hit) : (a.join b).join c = (a.join c).join b := by
  rw [join_assoc, join_comm b c, ← join_assoc]

instance : Gathers (Blows names) (Target names × Hit) where
  blank := ⟨.fill names .none, .none⟩
  add := Blows.add
  anyOrder := by
    rintro ⟨⟨foes, _⟩, hero⟩ ⟨r | _, h⟩ ⟨r' | _, h'⟩ <;> simp only [Blows.add, Crowd.modify, Hit.join_right_comm]
    congr 2
    apply Array.ext (by simp)
    intro i _ _
    simp only [Array.getElem_modify]
    split <;> split <;> simp [Hit.join_right_comm]

@[always_inline, inline] def hit (target : Target names) (h : Hit) : Emits (Blows names) Unit := emit (target, h)

structure Everyone (names : Array Nat) where
  foes : Grid names
  hero : Vec2

/-- 敵と主人公の位置 -/
@[inline] def Scene.everyone (s : @& Scene names) : Everyone names := { foes := s.foesBeforeMove, hero := s.hero.pos }

@[always_inline, inline] def Everyone.within (e : Everyone names) (r : Float) (center : Vec2) : Each (Target names) :=
  ⟨fun init f =>
    let acc := (e.foes.within r center).fold init fun acc foe => f acc (.foe foe)
    if Vec2.dist center e.hero < r then f acc .hero else acc⟩

@[inline] def Everyone.pos (e : @& Everyone names) : Target names → Vec2
  | .foe r => e.foes.pos r
  | .hero => e.hero

structure Toll (names : Array Nat) where
  foes : Crowd.Sifted names Enemy.Alive Enemy.Fallen
  hero : Option Hero
  blows : Array Blow

structure Settled where
  battle : Battle
end Game
