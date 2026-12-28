import Game.Phase
namespace Game
open Igata

/-- 残光の形 -/
inductive Glow
  /-- 稲妻 -/
  | bolt (path : Array Vec2)
  /-- 衝撃波 -/
  | wave (center : Vec2) (reach : Float)
  /-- 爆発 -/
  | blast (center : Vec2) (reach : Float)

/-- 浮かぶ数字 -/
structure Pop where
  /-- 出た所 -/
  origin : Vec2
  /-- 傷の大きさ -/
  amount : Nat

/-- 演出 -/
structure Effects where
  /-- 最後に見た戦いの時刻 -/
  clock : Nat := 0
  /-- 倒れていく敵 -/
  dying : Trail 16 Enemy.Fallen := .empty
  /-- 被弾の光 -/
  flash : Trail 5 Nat := .empty
  /-- 残光 -/
  glows : Trail 14 Glow := .empty
  /-- 浮かぶ数字 -/
  pops : Trail 24 Pop := .empty
  /-- 咲いた知らせ -/
  blooms : Trail 80 Bloom := .empty
  /-- 部品を拾った知らせ -/
  loots : Trail 120 Unit := .empty

def Cue.fallen : Cue → Array Enemy.Fallen | .kill fallen => fallen | _ => #[]
def Cue.blows : Cue → Array Blow | .hit blows => blows | _ => #[]
def Cue.blooms : Cue → Array Bloom | .bloom blooms => blooms | _ => #[]
def Cue.loots : Cue → Array Unit | .loot count => .replicate count () | _ => #[]
def Cue.glows : Cue → Array Glow
  | .thunder path => #[.bolt path]
  | .wave center reach => #[.wave center reach]
  | .blast blasts => blasts.map fun b => .blast b.pos b.reach
  | _ => #[]

def Effects.next (e : Effects) (after : @& Phase) (cues : @& Array Cue) : Effects :=
  match after.battle? with
  | none => {}
  | some { clock, .. } =>
    if clock = e.clock then e else
      let blows := cues.flatMap Cue.blows
      { clock
        dying := e.dying.next (atMost := 120) (cues.flatMap Cue.fallen)
        flash := e.flash.next (blows.map (·.foe))
        glows := e.glows.next (atMost := 60) (cues.flatMap Cue.glows)
        pops := e.pops.next (atMost := 60) (blows.map fun b => { origin := b.pos, amount := b.power })
        blooms := e.blooms.next (cues.flatMap Cue.blooms)
        loots := e.loots.next (cues.flatMap Cue.loots) }
end Game
