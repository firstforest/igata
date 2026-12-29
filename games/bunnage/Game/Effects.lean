import Game.Phase
namespace Game
open Igata

/-- 続けて倒した勢い -/
structure Spree where
  /-- 続けて倒した数 -/
  count : Nat
  /-- 途切れるまで -/
  left : Pos

def Spree.lasting : Pos := 90
def Spree.next (spree : Option Spree) (fallen : Nat) : Option Spree :=
  match spree, fallen with
  | none, 0 => none
  | some s, 0 => s.left.pred?.map fun left => { s with left }
  | _, _ => some { count := (spree.map (·.count)).getD 0 + fallen, left := Spree.lasting }

/-- 走る足 -/
structure Footfall where
  /-- 足元 -/
  foot : Vec2
  /-- 走る向き -/
  way : Vec2
  /-- 体の大きさ -/
  size : Float

def Battle.footfall (b : Battle) (stride : Vec2) : Array Footfall :=
  if stride.len > 0.5 && b.clock % 6 = 0 then
    let r := b.hero.level.radius
    let side : Float := if b.clock % 12 = 0 then 1 else -1
    #[{ foot := b.hero.pos + ⟨side * r * 0.45, r * 0.9⟩, way := stride.unit, size := r }]
  else #[]

/-- 演出 -/
structure Effects where
  /-- 前の主人公の位置 -/
  stood : Vec2 := .zero
  /-- 歩いているか -/
  walking : Bool := false
  /-- 被弾の光 -/
  flash : Trail 7 Nat := .empty
  /-- 重くて動かない物 -/
  stuck : Trail 34 Nat := .empty
  /-- 受けた傷の数字 -/
  pops : Trail 34 Blowed := .empty
  /-- 壊れていく物 -/
  wrecks : Trail 26 Wreck := .empty
  /-- 土ぼこり -/
  dust : Trail 22 Landing := .empty
  /-- 足の煙 -/
  smoke : Trail 34 Footfall := .empty
  /-- 足踏みの輪 -/
  rings : Trail 20 Blast := .empty
  /-- 爆発の光 -/
  blasts : Trail 24 Blast := .empty
  /-- 投げた手 -/
  swing : Trail 12 Nat := .empty
  /-- 地面の揺れ -/
  quake : Trail 16 Float := .empty
  /-- 大きくなった -/
  growth : Trail 70 Level := .empty
  /-- 続けて倒した勢い -/
  spree : Option Spree := none
  /-- 勢いが伸びた -/
  cheer : Trail 10 Nat := .empty

def Cue.blows : Cue → Array Blowed | .hit blows => blows | _ => #[]
def Cue.stuck : Cue → Array Nat | .tooHeavy name => #[name] | _ => #[]
def Cue.wrecks : Cue → Array Wreck | .wreck wrecks => wrecks | _ => #[]
def Cue.dust : Cue → Array Landing | .thud places => places | .uproot place => (Array.range 6).map fun (k : Nat) => { pos := place + Vec2.polar 40 (k.fastFloat * 1.0472), size := 8 } | _ => #[]
def Cue.rings : Cue → Array Blast | .stomp places => places | .throw _ gust => #[gust] | _ => #[]
def Cue.blasts : Cue → Array Blast | .blast blasts => blasts | _ => #[]
def Cue.swing : Cue → Array Nat | .throw weight _ => #[weight] | _ => #[]
def Cue.quake : Cue → Array Float | .blast _ => #[9] | .stomp _ => #[6] | .thud _ => #[1.5] | .uproot _ => #[8] | .wreck wrecks => #[min 6 (0.6 * wrecks.size.fastFloat)] | .hurt => #[3] | _ => #[]
def Cue.growth : Cue → Array Level | .levelUp level => #[level] | _ => #[]

def strongest (count : Nat) (blows : Array Blowed) : Array Blowed := (blows.qsort fun a b => a.power > b.power).extract 0 count

def Effects.next (e : Effects) (after : @& Phase) (cues : @& Array Cue) : Effects :=
  match after.battle? with
  | none => {}
  | some b =>
    let fallen := fallenFoes (cues.flatMap Cue.wrecks)
    if cues.any (· matches .start) then { stood := b.hero.pos } else
      { stood := b.hero.pos, walking := Vec2.dist b.hero.pos e.stood > 0.5
        flash := e.flash.next (cues.flatMap Cue.blows |>.map (·.name))
        stuck := e.stuck.next (cues.flatMap Cue.stuck)
        pops := e.pops.next (strongest 6 (cues.flatMap Cue.blows))
        wrecks := e.wrecks.next (cues.flatMap Cue.wrecks)
        dust := e.dust.next (atMost := 24) (cues.flatMap Cue.dust)
        smoke := e.smoke.next (b.footfall (b.hero.pos - e.stood))
        rings := e.rings.next (cues.flatMap Cue.rings)
        blasts := e.blasts.next (cues.flatMap Cue.blasts)
        swing := e.swing.next (cues.flatMap Cue.swing)
        quake := e.quake.next (cues.flatMap Cue.quake)
        growth := e.growth.next (cues.flatMap Cue.growth)
        spree := Spree.next e.spree fallen
        cheer := e.cheer.next (if fallen > 0 then #[fallen] else #[]) }
end Game
