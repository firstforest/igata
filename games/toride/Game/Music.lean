import Game.World
import Game.Decide
import Game.Tuning
namespace Game
open Igata Sound

def lute (loud : Float) : Instrument := fun hz sec => tone .triangle hz (sec + 0.25) loud ++ tone .square hz 0.04 (loud * 0.25)
def cello (loud : Float) : Instrument := fun hz sec => held .saw hz sec loud ++ held .triangle hz sec loud
def horn (loud : Float) : Instrument := fun hz sec => held .square hz sec loud ++ held .triangle (hz * 2) sec (loud * 0.6)
def flute (loud : Float) : Instrument := fun hz sec => held .sine hz sec loud ++ held .triangle (hz * 2) sec (loud * 0.2)

def drum : Char → Option Sound
  | 'D' => some (slide .sine 120 40 0.26 0.42 ++ slide .noise 600 120 0.05 0.1)
  | 'd' => some (slide .sine 180 85 0.11 0.24)
  | 's' => some (slide .noise 2800 900 0.1 0.12)
  | _ => none

/-- 戦いの曲の重なり -/
inductive SiegeLayer | strings | bass | horns | drums | alarm
instance : Listed SiegeLayer where
  all := #[.strings, .bass, .horns, .drums, .alarm]
  complete l := by cases l <;> simp

def siege : Song SiegeLayer := .write 108 (steps := 16) (bars := 32) fun
  | .strings => .tune (lute 0.1) [
      "d4 . . . f4 . a4 . d5 . a4 . f4 g4 a4 .",
      "g4 . e4 . c4 d4 e4 . g4 - - - . . . .",
      "d4 . . . f4 . a4 . d5 . c5 . a4 g4 f4 .",
      "e4 . c4 . a3 b3 c4 . e4 - - - . . . .",
      "c5 . a4 . f4 . a4 . c5 - - - a4 . g4 .",
      "c5 - - - b4 a4 g4 . e4 - - - . . . .",
      "d4 . g4 . b4 . d5 . g4 . b4 . d5 . b4 .",
      "c#5 - - - a4 . e4 . a4 - - - . . . .",
      "d4 . f4 . a4 - - - f4 . a4 . d5 . a4 .",
      "c5 - - - g4 . e4 . g4 - - - . . . .",
      "a4 . c5 . f5 - - - c5 . a4 . f4 . a4 .",
      "b4 - - - d5 c5 b4 . g4 - - - . . . .",
      "a4 . . . e5 . c5 . a4 . c5 . e4 f4 g4 .",
      "a4 . f4 . c4 d4 f4 . a4 - - - . . . .",
      "b4 . g4 . d4 . g4 . b4 . d5 . g4 a4 b4 .",
      "c#5 - - - e5 . c#5 . a4 - - - . . . .",
      "f4 - a4 - c5 - - - a4 - f4 - a4 - c5 -",
      "g4 - - - f4 . d4 . e4 - - - . . . .",
      "g4 - b4 - d5 - - - b4 - g4 - b4 - d5 -",
      "a4 - - - g4 . e4 . f4 - - - . . . .",
      "c5 - - - a4 - c5 - f5 - - - c5 - a4 -",
      "g4 . c5 . e5 - - - d5 . c5 . g4 . a4 .",
      "b4 - - - g4 . b4 . d5 - - - c5 . b4 .",
      "a4 . c#5 . e5 - - - c#5 . a4 . . . . .",
      "d4 . f4 . a4 . f4 . d5 - - - - - - -",
      ". . . . . . . . a4 . f4 . e4 . d4 .",
      "g4 . b4 . d5 . b4 . g5 - - - - - - -",
      ". . . . . . . . d5 . b4 . a4 . g4 .",
      "a3 . c4 . e4 . c4 . a4 - - - e4 . c4 .",
      "c4 . e4 . g4 . e4 . c5 - - - g4 . e4 .",
      "d4 e4 g4 . b4 . g4 . d4 e4 g4 . b4 . d5 .",
      "c#5 b4 a4 . e4 . a4 . c#5 b4 a4 . g4 f4 e4 ."]
  | .bass => .tune (cello 0.06) [
      "d2 - - - - - - . d2 - - - a2 - - .",
      "c2 - - - - - - - g2 - - - c2 - - .",
      "d2 - - - - - - . d2 - - - a2 - - .",
      "a2 - - - - - - - e2 - - - a2 - - .",
      "f2 - - - - - - . f2 - - - c3 - - .",
      "c2 - - - - - - - g2 - - - c2 - - .",
      "g2 - - - - - - . g2 - - - d3 - - .",
      "a2 - - - - - - - e2 - - - a2 - - .",
      "d2 - - - - - - . d2 - - - a2 - - .",
      "c2 - - - - - - - g2 - - - c2 - - .",
      "f2 - - - - - - . f2 - - - c3 - - .",
      "g2 - - - - - - - d3 - - - g2 - - .",
      "a2 - - - - - - . a2 - - - e2 - - .",
      "f2 - - - - - - - c3 - - - f2 - - .",
      "g2 - - - - - - . g2 - - - d3 - - .",
      "a2 - - - - - - - e2 - - - a2 - - .",
      "f2 - - . f2 - c3 - f2 - - . c3 - f2 -",
      "c2 - - . c2 - g2 - c2 - - . g2 - c2 -",
      "g2 - - . g2 - d3 - g2 - - . d3 - g2 -",
      "d2 - - . d2 - a2 - d2 - - . a2 - d2 -",
      "f2 - - . f2 - c3 - f2 - - . c3 - f2 -",
      "c2 - - . c2 - g2 - c2 - - . g2 - c2 -",
      "g2 - - . g2 - d3 - g2 - - . d3 - g2 -",
      "a2 - - . a2 - e2 - a2 - - . e2 - a2 -",
      "d2 - - - - - - - - - - - - - - .",
      "d2 - - - - - - - - - - - - - - .",
      "g2 - - - - - - - - - - - - - - .",
      "g2 - - - - - - - - - - - - - - .",
      "a2 - - . a2 - - . a2 - - . e2 - - .",
      "c2 - - . c2 - - . c2 - - . g2 - - .",
      "g2 - - . g2 - - . g2 - - . d3 - - .",
      "a2 - - . a2 - - . a2 - - . c#3 - - ."]
  | .horns => .tune (horn 0.04) [
      "d5 - f5 - g5 - f5 - a5 - - - - - - -",
      ". . . . . . . . g5 - e5 - d5 - c5 -",
      "d5 - f5 - g5 - f5 - a5 - - - - - - -",
      ". . . . . . . . a5 - g5 - e5 - c5 -",
      "f5 - - - g5 - a5 - c6 - - - a5 - f5 -",
      "g5 - - - - - - - e5 - g5 - c6 - g5 -",
      "b5 - - - a5 - g5 - d6 - - - b5 - g5 -",
      "a5 - - - - - - - - - - - . . . .",
      "d5 - f5 - g5 - f5 - a5 - - - - - - -",
      ". . . . . . . . c6 - b5 - g5 - e5 -",
      "a5 - - - - - - - f5 - a5 - g5 - f5 -",
      "g5 - - - - - - - d5 - - - . . . .",
      "e5 - a5 - b5 - a5 - c6 - - - - - - -",
      ". . . . . . . . a5 - g5 - f5 - c5 -",
      "d5 - g5 - a5 - g5 - b5 - - - g5 - b5 -",
      "a5 - - - - - - - . . . . . . . .",
      "c6 - - - - - - - a5 - - - f5 - - -",
      "g5 - - - - - - - . . . . . . . .",
      "b5 - - - - - - - g5 - - - d5 - - -",
      "a5 - - - - - - - . . . . . . . .",
      "c6 - - - - - - - a5 - c6 - a5 - f5 -",
      "e5 - - - - - - - g5 - - - c6 - - -",
      "b5 - - - a5 - g5 - b5 - - - g5 - - -",
      "a5 - - - - - - - . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      "f5 - - - a5 - - - . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      "g5 - - - b5 - - - . . . . . . . .",
      "c5 - e5 - a5 - - - - - - - . . . .",
      "e5 - g5 - c6 - - - - - - - . . . .",
      "d5 - - - - - - - g5 - - - - - - -",
      "a5 - - - - - - - g5 - e5 - c#5 - a4 -"]
  | .drums => .loop (every := 4) (.beats drum [
      "D..ds.d.D..ds.dd",
      "D..ds.d.D..ds.dd",
      "D..ds.d.D..ds.dd",
      "D..ds.d.D.d.sdsd"])
  | .alarm => .loop (every := 1) (.tune (horn 0.03) ["a6 . a6 . . . . . a6 . a6 . . . . ."])

/-- 静かな曲の重なり -/
inductive VigilLayer | melody | strings | ground
instance : Listed VigilLayer where
  all := #[.melody, .strings, .ground]
  complete l := by cases l <;> simp

def vigil : Song VigilLayer := .write 80 (steps := 16) (bars := 4) fun
  | .melody => .tune (flute 0.1) [
      "d5 - - - - - e5 - f5 - - - e5 - d5 -",
      "c5 - - - - - g4 - c5 - - - e5 - - -",
      "f5 - - - - - e5 - d5 - - - b4 - d5 -",
      "e5 - - - c#5 - - - a4 - - - . . . ."]
  | .strings => .tune (lute 0.11) [
      "d3 . a3 . d4 . f4 . a4 . f4 . d4 . a3 .",
      "c3 . g3 . c4 . e4 . g4 . e4 . c4 . g3 .",
      "g3 . b3 . d4 . g4 . b4 . g4 . d4 . b3 .",
      "a3 . c#4 . e4 . a4 . c#5 . a4 . e4 . c#4 ."]
  | .ground => .tune (flute 0.12) [
      "d3 - - - - - - - - - - - - - - -",
      "c3 - - - - - - - - - - - - - - -",
      "g2 - - - - - - - - - - - - - - -",
      "a2 - - - - - - - - - - - - - - -"]

def ruin : Song VigilLayer := .write 60 (steps := 16) (bars := 4) fun
  | .melody => .tune (flute 0.12) [
      "a4 - - - f4 - - - d4 - - - - - - -",
      "g4 - - - d4 - - - bb3 - - - - - - -",
      "f4 - - - d4 - - - a3 - - - - - - -",
      "e4 - - - c#4 - - - a3 - - - - - - -"]
  | .strings => .tune (lute 0.09) [
      "d3 . . . a3 . . . f4 . . . a3 . . .",
      "g3 . . . bb3 . . . d4 . . . bb3 . . .",
      "d3 . . . a3 . . . f4 . . . a3 . . .",
      "a3 . . . c#4 . . . e4 . . . c#4 . . ."]
  | .ground => .tune (flute 0.12) [
      "d3 - - - - - - - - - - - - - - -",
      "g2 - - - - - - - - - - - - - - -",
      "d3 - - - - - - - - - - - - - - -",
      "a2 - - - - - - - - - - - - - - -"]

def hornsFrom : Nat := 6

def Army.soldiers (a : @& Army names foes) : Nat := (a.refs (·.isSoldier)).size
def Army.isRaiding (a : @& Army names foes) : Bool := a.units.any fun u => u.isSoldier && !u.isGuarding
def Soldier.isEngaging (s : Soldier names) (pos : Vec2) (foe : Side) (foes : @& Grid names) : Bool :=
  let spots := (s.target pos foe foes).isSome
  match s.duty with
  | .guard _ => spots
  | .march m => m.manner = .fighting && spots
  | .chase _ => true
def Battle.isEngaging (b : Battle) : Bool :=
  let foes : Grid b.names.theirs := .build 40 b.armies.theirs.units
  b.armies.mine.units.any fun u => match u.role with
    | .soldier s => s.isEngaging u.pos .theirs foes
    | .worker _ => false
def Keep.crumbling (k : Keep) : Bool := k.health.now.val * 3 ≤ k.health.max.val

def fighting (b : Battle) : List Playing :=
  [siege.play fun
    | .strings | .bass => 1
    | .horns => if b.armies.mine.soldiers ≥ hornsFrom then 1 else 0
    | .drums => if b.armies.theirs.isRaiding || b.isEngaging then 1 else 0
    | .alarm => if b.armies.mine.keep.crumbling then 1 else 0]

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .title _ => [vigil.play fun _ => 1]
  | .playing p => fighting p.battle
  | .over o => match o.verdict with
    | .won => [siege.play fun | .strings | .horns => 0.8 | .bass => 0.5 | .drums | .alarm => 0]
    | .lost => [ruin.play fun _ => 1]

plays music
end Game
