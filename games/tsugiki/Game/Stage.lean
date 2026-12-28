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
  /-- 立ち止まっているか -/
  still : Bool
  /-- ランの中の木 -/
  canopy : Canopy
  /-- 咲いたスキルの合計 -/
  arsenal : Arsenal
  /-- 生きている敵 -/
  foes : Crowd names Enemy.Alive
  /-- 動く前の敵の位置 -/
  foesBeforeMove : Grid names
  /-- 場の物 -/
  props : Props names
  /-- 着弾 -/
  landed : Array (Ref names × Nat)
  /-- いま起こる爆発 -/
  bursting : Array Blast
  /-- 撃ったか -/
  fired : Bool
  /-- 次に撃つまで -/
  cooldown : Nat
  /-- 次の通し番号 -/
  nextName : Nat
  /-- 倒した数 -/
  kills : Nat
  /-- 拾った部品 -/
  found : Array Part

structure Blows (names : Array Nat) where
  private mk ::
  foes : Crowd names Hit
  hero : Hit

@[inline] def Blows.add (b : Blows names) : Target names × Hit → Blows names
  | (.foe r, h) => { b with foes := b.foes.modify r (·.join h) }
  | (.hero, h) => { b with hero := b.hero.join h }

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

structure Toll (names : Array Nat) where
  foes : Crowd.Sifted names Enemy.Alive Enemy.Fallen
  hero : Option Hero
  blows : Array Blow

structure Gleaned where
  /-- 残った石 -/
  gems : Array Gem
  /-- 残った木の実 -/
  fruits : Array Fruit
  /-- 残った部品 -/
  loots : Array Loot
  /-- 拾った部品 -/
  found : Array Part
  /-- 1ステップの行い -/
  deeds : Deeds

structure Growth where
  /-- 育った木 -/
  canopy : Canopy
  /-- いま咲いた花 -/
  blooms : Array Bloom

structure Settled where
  battle : Battle
end Game
