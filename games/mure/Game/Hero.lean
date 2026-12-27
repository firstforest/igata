import Igata
import Game.Enemy
namespace Game
open Igata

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
  /-- 雷を落とす -/
  | thunder
  /-- 衝撃波 -/
  | wave
  /-- 貫く槍 -/
  | spear
deriving DecidableEq, Inhabited

instance : Listed Upgrade where
  all := #[.more, .power, .haste, .venom, .chill, .blade, .heal, .thunder, .wave, .spear]
  complete a := by cases a <;> simp
def Upgrade.label : Upgrade → String
  | .more => "弾をふやす" | .power => "威力アップ" | .haste => "連射アップ" | .venom => "毒の弾"
  | .chill => "氷の弾" | .blade => "回る刃" | .heal => "傷を治す" | .thunder => "雷" | .wave => "衝撃波" | .spear => "貫く槍"
def Upgrade.about : Upgrade → String
  | .more => "一度に撃つ弾が増える" | .power => "弾の傷が深くなる" | .haste => "弾を撃つ間が短くなる" | .venom => "弾が当たった敵を毒にする"
  | .chill => "弾が当たった敵を凍らせる" | .blade => "まわりを回る刃が増える" | .heal => "体力が戻る" | .thunder => "敵から敵へ渡る雷を落とす"
  | .wave => "まわりの敵を押しのける" | .spear => "敵を貫いて進む槍を投げる"

/-- 強化の選択肢 -/
structure Offers where
  /-- 選択肢1 -/
  a : Upgrade
  /-- 選択肢2 -/
  b : Upgrade
  /-- 選択肢3 -/
  c : Upgrade
  /-- 重ならない -/
  distinct : a ≠ b ∧ b ≠ c ∧ a ≠ c

/-- 札の位置 -/
inductive Pick
  /-- 左 -/
  | a
  /-- 中 -/
  | b
  /-- 右 -/
  | c
deriving Nonempty, DecidableEq

instance : Listed Pick where
  all := #[.a, .b, .c]
  complete p := by cases p <;> simp
def Offers.get (o : Offers) : Pick → Upgrade | .a => o.a | .b => o.b | .c => o.c

def Offers.draw : Rand Offers := do
  let all : Array Upgrade := Listed.all
  let i := (← Rand.below (Listed.all : Array Upgrade).size).val; let j := i + 1 + (← Rand.below 3).val; let k := i + 4 + (← Rand.below 3).val
  let pick (n : Nat) : Upgrade := all[n % all.size]'(Nat.mod_lt n (by decide))
  let (a, b, c) := (pick i, pick j, pick k)
  return if h : a ≠ b ∧ b ≠ c ∧ a ≠ c then ⟨a, b, c, h⟩ else ⟨.more, .power, .haste, by decide⟩

/-- 武器の育ち具合 -/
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
  /-- 雷の渡る数 -/
  thunder : Fin 9
  /-- 衝撃波の強さ -/
  wave : Fin 9
  /-- 槍の強さ -/
  spear : Fin 9
deriving Inhabited

def raise (n : Fin 9) : Fin 9 := ⟨min (n.val + 1) 8, by omega⟩

/-- 主人公 -/
structure Hero has Located, Living, Poisonable, Freezable, Burnable, Pushable where
  /-- 向き -/
  facing : Vec2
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
  { pos := .zero, poison := none, frost := none, burn := none, drift := .zero, facing := ⟨1, 0⟩, health := .full 12, guard := none, level := 1, xp := 0, arsenal := ⟨0, 0, 0, false, false, 0, 0, 0, 0⟩ }
def xpToNext (h : Hero) : Nat := 4 + h.level.val * 4
def improve (h : Hero) (u : Upgrade) : Hero :=
  let a := h.arsenal
  match u with
  | .more => { h with arsenal := { a with more := raise a.more } }
  | .power => { h with arsenal := { a with power := raise a.power } }
  | .haste => { h with arsenal := { a with haste := raise a.haste } }
  | .venom => { h with arsenal := { a with venom := true } }
  | .chill => { h with arsenal := { a with chill := true } }
  | .blade => { h with arsenal := { a with blades := raise a.blades } }
  | .heal => { h with health := h.health.heal 6 }
  | .thunder => { h with arsenal := { a with thunder := raise a.thunder } }
  | .wave => { h with arsenal := { a with wave := raise a.wave } }
  | .spear => { h with arsenal := { a with spear := raise a.spear } }
def shotHit (h : Hero) : Hit := { power := 2 + h.arsenal.power.val, venom := if h.arsenal.venom then 180 else 0, chill := h.arsenal.chill }
end Hero
end Game
