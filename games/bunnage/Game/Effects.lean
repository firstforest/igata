import Game.Phase
import Game.Tuning
namespace Game
open Igata

/-- 演出 -/
structure Effects where
  /-- 見ている所 -/
  eye : Camera := { focus := .zero }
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
  dust : Trail 22 Vec2 := .empty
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

def Cue.blows : Cue → Array Blowed | .hit blows => blows | _ => #[]
def Cue.stuck : Cue → Array Nat | .tooHeavy name => #[name] | _ => #[]
def Cue.wrecks : Cue → Array Wreck | .wreck wrecks => wrecks | _ => #[]
def Cue.dust : Cue → Array Vec2 | .thud places => places | _ => #[]
def Cue.rings : Cue → Array Blast | .stomp places => places | _ => #[]
def Cue.blasts : Cue → Array Blast | .blast blasts => blasts | _ => #[]
def Cue.swing : Cue → Array Nat | .throw weight => #[weight] | _ => #[]
def Cue.quake : Cue → Array Float | .blast _ => #[9] | .stomp _ => #[6] | .thud _ => #[1.5] | .hurt => #[3] | _ => #[]
def Cue.growth : Cue → Array Level | .levelUp level => #[level] | _ => #[]

variable [Tuning]

def Hero.view (h : Hero) : Float := zoom.val * (1.06 - 0.06 * h.level.val.fastFloat)
def Battle.eyeAt (_b : Battle) (eye : Camera) : Camera := eye.within { corner := .zero, size := landSize }
def Battle.gaze (b : Battle) : Vec2 := b.hero.pos + b.hero.facing * (40 : Float)

def Battle.chasedBy (b : Battle) (eye : Camera) : Camera :=
  let eye := { eye with zoom := eye.zoom + (b.hero.view - eye.zoom) * 0.05 }
  b.eyeAt (eye.follow b.gaze (x := { rate := 0.09 }) (y := { rate := 0.09 }))

def Effects.next (e : Effects) (after : @& Phase) (cues : @& Array Cue) : Effects :=
  match after.battle? with
  | none => {}
  | some b =>
    if cues.any (· matches .start) then { eye := b.eyeAt { focus := b.gaze, zoom := b.hero.view }, stood := b.hero.pos } else
      { eye := b.chasedBy e.eye, stood := b.hero.pos, walking := Vec2.dist b.hero.pos e.stood > 0.5
        flash := e.flash.next (cues.flatMap Cue.blows |>.map (·.name))
        stuck := e.stuck.next (cues.flatMap Cue.stuck)
        pops := e.pops.next (cues.flatMap Cue.blows)
        wrecks := e.wrecks.next (cues.flatMap Cue.wrecks)
        dust := e.dust.next (cues.flatMap Cue.dust)
        rings := e.rings.next (cues.flatMap Cue.rings)
        blasts := e.blasts.next (cues.flatMap Cue.blasts)
        swing := e.swing.next (cues.flatMap Cue.swing)
        quake := e.quake.next (cues.flatMap Cue.quake)
        growth := e.growth.next (cues.flatMap Cue.growth) }
end Game
