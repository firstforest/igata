import Igata
import Game.Enemy
/-! 主人公と強化の規則。 -/
namespace Game
open Igata

/-- 体力。上限を超えた値は作れない。 -/
structure Health where
  /-- いまの体力 -/
  now : Pos
  /-- 上限 -/
  max : Pos
  /-- 上限を超えない -/
  le : now.val ≤ max.val

namespace Health
def full (max : Pos) : Health := ⟨max, max, Nat.le_refl _⟩
/-- 傷を受ける。尽きたら `none`。 -/
def hurt (h : Health) (d : Nat) : Option Health :=
  if lt : d < h.now.val then some ⟨⟨h.now.val - d, by omega⟩, h.max, by have := h.le; simp; omega⟩ else none
def heal (h : Health) (d : Nat) : Health := ⟨h.now.heal d h.max, h.max, by simp [Pos.heal]; omega⟩
end Health

/-- 強化の種類 -/
inductive Upgrade
  /-- 弾を増やす -/
  | more
  /-- 威力を上げる -/
  | power
  /-- 連射を速める -/
  | haste
  /-- 弾に毒をぬる -/
  | venom
  /-- 弾で凍らせる -/
  | chill
  /-- 回る刃を増やす -/
  | blade
  /-- 傷を治す -/
  | heal
deriving DecidableEq, Inhabited

def Upgrade.all : Array Upgrade := #[.more, .power, .haste, .venom, .chill, .blade, .heal]
def Upgrade.label : Upgrade → String
  | .more => "弾をふやす" | .power => "威力アップ" | .haste => "連射アップ" | .venom => "毒の弾"
  | .chill => "氷の弾" | .blade => "回る刃" | .heal => "傷を治す"

/-- 強化の選択肢。3つは必ず別々。 -/
structure Offers where
  /-- 選択肢1 -/
  a : Upgrade
  /-- 選択肢2 -/
  b : Upgrade
  /-- 選択肢3 -/
  c : Upgrade
  /-- 重ならない -/
  distinct : a ≠ b ∧ b ≠ c ∧ a ≠ c

def Offers.draw : Rand Offers := do
  let i := (← Rand.below 7).val; let j := i + 1 + (← Rand.below 3).val; let k := i + 4 + (← Rand.below 3).val
  let pick (n : Nat) : Upgrade := Upgrade.all[n % 7]!
  let (a, b, c) := (pick i, pick j, pick k)
  return if h : a ≠ b ∧ b ≠ c ∧ a ≠ c then ⟨a, b, c, h⟩ else ⟨.more, .power, .haste, by decide⟩

/-- 武器の育ち具合。どれも0〜8段階。 -/
structure Arsenal where
  /-- 弾の数 -/
  more : Fin 9
  /-- 威力 -/
  power : Fin 9
  /-- 連射 -/
  haste : Fin 9
  /-- 毒 -/
  venom : Bool
  /-- 氷 -/
  chill : Bool
  /-- 刃の数 -/
  blades : Fin 9
deriving Inhabited

/-- 1段階上げる。上限で止まる。 -/
def up (n : Fin 9) : Fin 9 := ⟨min (n.val + 1) 8, by omega⟩

/-- 主人公 -/
structure Hero has Located where
  /-- 向き -/
  facing : Vec2
  /-- 体力 -/
  health : Health
  /-- 無敵の残り -/
  guard : Option Pos
  /-- レベル -/
  level : Pos
  /-- 経験値 -/
  xp : Nat
  /-- 武器 -/
  arsenal : Arsenal

namespace Hero
def fresh : Hero :=
  { pos := .zero, facing := ⟨1, 0⟩, health := .full 12, guard := none, level := 1, xp := 0, arsenal := ⟨0, 0, 0, false, false, 0⟩ }
/-- 次のレベルに要る経験値 -/
def need (h : Hero) : Nat := 4 + h.level.val * 4
def improve (h : Hero) (u : Upgrade) : Hero :=
  let a := h.arsenal
  match u with
  | .more => { h with arsenal := { a with more := up a.more } }
  | .power => { h with arsenal := { a with power := up a.power } }
  | .haste => { h with arsenal := { a with haste := up a.haste } }
  | .venom => { h with arsenal := { a with venom := true } }
  | .chill => { h with arsenal := { a with chill := true } }
  | .blade => { h with arsenal := { a with blades := up a.blades } }
  | .heal => { h with health := h.health.heal 6 }
/-- 弾1発の中身 -/
def shotHit (h : Hero) : Hit := ⟨2 + h.arsenal.power.val, h.arsenal.venom, h.arsenal.chill⟩
end Hero
end Game
