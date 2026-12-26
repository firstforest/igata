import Game.World
namespace Game
open Igata

/-- 当てる相手 -/
inductive Target (names : Array Nat)
  /-- 敵 -/
  | foe (ref : Ref names)
  /-- 主人公 -/
  | hero

/-- 動き終えた場 -/
structure Scene (names : Array Nat) where
  /-- 経過ステップ -/
  clock : Nat
  /-- 主人公 -/
  hero : Hero
  /-- 生きている敵 -/
  foes : Crowd names Enemy.Alive
  /-- 近くを探す表(動く前の位置) -/
  near : Grid names
  /-- 飛び続ける弾 -/
  shots : Array (Shot names)
  /-- 着弾 -/
  landed : Array (Target names × Hit)
  /-- いま撃ったか -/
  fired : Bool
  /-- 次に撃つまで -/
  cooldown : Nat
  /-- 倒れていく敵 -/
  dying : Array Enemy.Dying
  /-- 浮かぶ数字 -/
  pops : Array Pop

/-- 締めた一撃 -/
structure Blows (names : Array Nat) where
  private mk ::
  /-- 敵が受ける -/
  foes : Crowd names Hit
  /-- 主人公が受ける -/
  hero : Hit

/-- 書きかけの一撃 -/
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

def Blows.gather (scene : @& Scene names) (attacks : List (Attack names)) : Blows names :=
  
  (attacks.foldl (fun ledger (attack : Attack names) => attack scene ledger) (Ledger.blank names)).blows

/-- 受けた結果 -/
structure Toll (names : Array Nat) where
  /-- 残った敵と倒れた敵 -/
  foes : Crowd.Sifted names Enemy.Alive Enemy.Dying
  /-- 立っている主人公 -/
  hero : Option Hero
  /-- 新しく浮かぶ数字 -/
  pops : Array Pop
end Game
