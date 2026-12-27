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
  | burst (center : Vec2)
  /-- 手当て -/
  | mend (center : Vec2)

/-- 浮かぶ数字 -/
structure Pop where
  /-- 出た所 -/
  origin : Vec2
  /-- 傷の大きさ -/
  amount : Nat

/-- 演出 -/
structure Effects where
  /-- 場面が変わってから -/
  scene : Since Nat
  /-- 最後に見た戦いの時刻 -/
  clock : Nat := 0
  /-- 説明を開け閉めしてから -/
  detail : Since Fold := .start .closed
  /-- 倒れていく敵 -/
  dying : Trail 16 Enemy.Fallen := .empty
  /-- 被弾の光 -/
  flash : Trail 5 Nat := .empty
  /-- 残光 -/
  glows : Trail 14 Glow := .empty
  /-- 浮かぶ数字 -/
  pops : Trail 28 Pop := .empty

def Cue.fallen : Cue → Array Enemy.Fallen | .kill fallen => fallen | _ => #[]
def Cue.blows : Cue → Array Blow | .hit blows => blows | _ => #[]
def Cue.glows : Cue → Array Glow
  | .thunder path => #[.bolt path]
  | .wave center reach => #[.wave center reach]
  | .burst centers => centers.map .burst
  | .mend centers => centers.map .mend
  | _ => #[]

def Effects.start (p : Phase) : Effects := { scene := .start p.ctorIdx }

def Effects.next (e : Effects) (after : @& Phase) (cues : @& Array Cue) : Effects :=
  let scene := e.scene.next after.ctorIdx
  let detail := match after with | .choosing c => e.detail.next c.desk.detail | _ => .start .closed
  match after.clock? with
  | none => { scene }
  | some clock =>
    if clock = e.clock then { e with scene, detail } else
      let blows := cues.flatMap Cue.blows
      { scene, detail, clock
        dying := e.dying.next (cues.flatMap Cue.fallen)
        flash := e.flash.next (blows.map (·.foe))
        glows := e.glows.next (cues.flatMap Cue.glows)
        pops := e.pops.next (atMost := 80) (blows.map fun b => { origin := b.pos, amount := b.power }) }
end Game
