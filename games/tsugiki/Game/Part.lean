import Igata
namespace Game
open Igata

/-- スキル -/
inductive Skill
  /-- 弾 -/
  | shot
  /-- 威力 -/
  | power
  /-- 連射 -/
  | haste
  /-- 貫通 -/
  | pierce
  /-- 刃 -/
  | blade
  /-- 雷 -/
  | thunder
  /-- 波 -/
  | wave
  /-- 爆発 -/
  | burst
  /-- 体力 -/
  | vigor
  /-- 実り -/
  | harvest
  /-- 倍化 -/
  | double
  /-- 写し -/
  | mimic
  /-- 促し -/
  | hurry
deriving DecidableEq, Inhabited

namespace Skill
instance : Listed Skill where
  all := #[.shot, .power, .haste, .pierce, .blade, .thunder, .wave, .burst, .vigor, .harvest, .double, .mimic, .hurry]
  complete a := by cases a <;> simp

def emblem : Skill → String
  | .shot => "弾" | .power => "威" | .haste => "速" | .pierce => "貫" | .blade => "刃" | .thunder => "雷" | .wave => "波"
  | .burst => "爆" | .vigor => "体" | .harvest => "実" | .double => "倍" | .mimic => "写" | .hurry => "促"

def label : Skill → String
  | .shot => "弾をふやす" | .power => "威力アップ" | .haste => "連射アップ" | .pierce => "貫通" | .blade => "回る刃" | .thunder => "雷"
  | .wave => "衝撃波" | .burst => "誘爆" | .vigor => "体力アップ" | .harvest => "実り" | .double => "倍化" | .mimic => "写し" | .hurry => "促し"

def about : Skill → String
  | .shot => "一度に撃つ弾が1つ増える"
  | .power => "すべての攻撃の威力が1.3倍になる"
  | .haste => "弾を撃つ間が短くなる"
  | .pierce => "弾が貫く敵が1体増える"
  | .blade => "まわりを回る刃が1枚増える"
  | .thunder => "敵から敵へ渡る雷を落とす"
  | .wave => "まわりの敵を傷つけて押しのける"
  | .burst => "倒した敵が爆発する"
  | .vigor => "体力の上限が5増えて、5治る"
  | .harvest => "手に入る経験値が増える"
  | .double => "すぐ下のスキルの効果を2倍にする"
  | .mimic => "すぐ上のスキルと同じ物になる"
  | .hurry => "下の枝すべての解放条件を軽くする"

instance : Savable Skill := .ofNames "Skill" emblem .shot
end Skill

/-- 解放条件 -/
inductive Need
  /-- 経験値をためる -/
  | xp
  /-- 敵を倒す -/
  | kills
  /-- 傷つかずにいる -/
  | unhurt
  /-- 木の実を拾う -/
  | fruit
  /-- 立ち止まる -/
  | still
deriving DecidableEq, Inhabited

namespace Need
instance : Listed Need where
  all := #[.xp, .kills, .unhurt, .fruit, .still]
  complete a := by cases a <;> simp

def emblem : Need → String
  | .xp => "経" | .kills => "倒" | .unhurt => "無" | .fruit => "果" | .still => "止"

def base : Need → (depth : Nat) → Nat
  | .xp, 0 => 20 | .xp, 1 => 80 | .xp, 2 => 320 | .xp, _ => 1200
  | .kills, 0 => 15 | .kills, 1 => 60 | .kills, 2 => 220 | .kills, _ => 700
  | .unhurt, 0 => 480 | .unhurt, 1 => 840 | .unhurt, 2 => 1320 | .unhurt, _ => 2100
  | .fruit, 0 => 1 | .fruit, 1 => 2 | .fruit, 2 => 4 | .fruit, _ => 6
  | .still, 0 => 180 | .still, 1 => 360 | .still, 2 => 600 | .still, _ => 960

def about (need : Need) (amount : Nat) : String :=
  match need with
  | .xp => s!"経験値を{amount}ためる(待っている枝で山分け)"
  | .kills => s!"敵を{amount}体倒す"
  | .unhurt => s!"{(amount + 59) / 60}秒間、傷つかずにいる"
  | .fruit => s!"木の実を{amount}個拾う"
  | .still => s!"合わせて{(amount + 59) / 60}秒、立ち止まる"

instance : Savable Need := .ofNames "Need" emblem .xp
end Need

/-- 部品 -/
structure Part where
  /-- 効果 -/
  skill : Skill
  /-- 解放条件 -/
  need : Need
deriving DecidableEq, Inhabited, Savable

namespace Part
def place (p : Part) : Nat :=
  ((Listed.all : Array Skill).idxOf p.skill) * (Listed.all : Array Need).size + (Listed.all : Array Need).idxOf p.need

def draw : Rand Part := do
  let skill := (Listed.all : Array Skill)[← Rand.below (Listed.all : Array Skill).size]
  let need := (Listed.all : Array Need)[← Rand.below (Listed.all : Array Need).size]
  return { skill, need }
end Part
end Game
