import Game.Stage
namespace Game
open Igata

def flameReach : Float := 260
def Flame.covers (f : Flame) (p : Vec2) : Bool :=
  let to := p - f.pos
  let along := to.x * f.aim.x + to.y * f.aim.y
  along > 0 && to.len < flameReach && along > to.len * 0.93

/-- 当てる -/
stage strike (scene : Scene names) : Blows names

/-- 着弾 -/
system landing in strike reads landed := do
  for (target, blow) in landed do hit target blow

def fiercest (power : α → Nat) (all : Array α) : Option α :=
  all.foldl (init := none) fun worst a => if worst.all fun w => power w < power a then some a else worst

/-- 体当たり -/
system bump in strike reads ground, bodies, hero := do
  let biting := (ground.around hero.level.radius hero.pos).filter fun s => s.bite > 0 && bodies.get s.body matches .prowling _
  if let some s := fiercest (·.bite) biting then hit .hero { power := s.bite, push := .of ((hero.pos - s.pos).unit * (5 : Float)) }

/-- 足踏み -/
system stomps in strike reads stomps, hero := do
  let reaching := stomps.filter fun s => Vec2.dist s.pos hero.pos < s.reach + hero.level.radius
  if let some s := fiercest (·.power) reaching then
    hit .hero { power := s.power, push := .of ((hero.pos - s.pos).unit * (10 : Float)) }

/-- 炎 -/
system breath in strike reads flames, hero := do
  for f in flames do
    if f.covers hero.pos then hit .hero { power := 3 }

/-- 投げた風 -/
system wind in strike reads gust, ground := do
  if let some g := gust then
    for s in ground.around g.reach g.pos do
      if s.isFoe then hit (.body s.body) { power := g.power, push := .of ((s.pos - g.pos).unit * (9 : Float)) }

/-- 爆発 -/
system blasts in strike reads blasts, ground := do
  for b in blasts do
    for s in ground.around b.reach b.pos do
      if s.feels then hit (.body s.body) { power := b.power, push := .of ((s.pos - b.pos).unit * (12 : Float)) }

assemble strike
end Game
