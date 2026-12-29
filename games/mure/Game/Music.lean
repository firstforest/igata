import Game.World
namespace Game
open Igata Sound

def pluck (loud : Float) : Instrument := fun hz sec => tone .triangle hz sec loud
def reed (loud : Float) : Instrument := fun hz sec => held .square hz sec loud
def bell (loud : Float) : Instrument := fun hz sec => tone .sine hz (sec + 0.5) loud ++ tone .sine (hz * 2) (sec + 0.2) (loud * 0.3)

def kit : Char → Option Sound
  | 'k' => some (slide .sine 150 45 0.14 0.5)
  | 's' => some (slide .noise 3200 900 0.11 0.2)
  | 'h' => some (slide .noise 9000 7000 0.03 0.07)
  | _ => none

/-- 戦いの曲の重なり -/
inductive MarchLayer | drums | bass | chords | lead | alarm
instance : Listed MarchLayer where
  all := #[.drums, .bass, .chords, .lead, .alarm]
  complete l := by cases l <;> simp

def march : Song MarchLayer := .write 138 (steps := 16) (bars := 32) fun
  | .drums => .loop (every := 4) (.beats kit [
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.s.s.ss"])
  | .bass => .tune (reed 0.10) [
      "a2 - . a2 . a2 a2 - a2 - . a2 . g2 g2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . g2 g2 -",
      "f2 - . f2 . f2 f2 - f2 - . f2 . a2 a2 -",
      "g2 - . g2 . g2 g2 - g2 - . g2 . b2 b2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . e2 e2 -",
      "d2 - . d2 . d2 d2 - d2 - . d2 . g2 g2 -",
      "f2 - . f2 . f2 f2 - f2 - . f2 . d2 d2 -",
      "e2 - . e2 . e2 e2 - e2 - . e2 . b2 b2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . g2 g2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . g2 g2 -",
      "f2 - . f2 . f2 f2 - f2 - . f2 . a2 a2 -",
      "g2 - . g2 . g2 g2 - g2 - . g2 . b2 b2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . e2 e2 -",
      "d2 - . d2 . d2 d2 - d2 - . d2 . f2 f2 -",
      "e2 - . e2 . e2 e2 - e2 - . e2 . b2 b2 -",
      "a2 - . a2 . a2 a2 - a2 - . a2 . g2 g2 -",
      "f2 - f2 . c3 - f2 . f2 - f2 . c3 - a2 -",
      "g2 - g2 . d3 - g2 . g2 - g2 . d3 - b2 -",
      "c3 - c3 . g2 - c3 . c3 - c3 . g2 - g2 -",
      "a2 - a2 . e3 - a2 . a2 - a2 . e3 - g2 -",
      "f2 - f2 . c3 - f2 . f2 - f2 . c3 - a2 -",
      "g2 - g2 . d3 - g2 . g2 - g2 . d3 - f2 -",
      "e2 - e2 . b2 - e2 . e2 - e2 . b2 - d2 -",
      "e2 - e2 . b2 - e2 . e2 - e2 . b2 - b2 -",
      "d2 - - - - - . . d2 - - - a2 - . .",
      "d2 - - - - - . . d2 - - - g2 - g2 .",
      "a2 - - - - - . . a2 - - - e3 - . .",
      "a2 - - - - - . . a2 - - - g2 - g2 .",
      "f2 - - - - - . . f2 - - - c3 - . .",
      "g2 - - - - - . . g2 - - - f2 - f2 .",
      "e2 - - - - - . . e2 - - - b2 - . .",
      "e2 - - - - - . . e2 - - - b2 - b2 ."]
  | .chords => .tune (pluck 0.13) [
      "a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5",
      "a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5",
      "f3 c4 f4 a4 f3 c4 f4 a4 f3 c4 f4 a4 f3 c4 f4 a4",
      "g3 d4 g4 b4 g3 d4 g4 b4 g3 d4 g4 b4 g3 d4 g4 b4",
      "a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5 a3 e4 a4 c5",
      "d3 a3 d4 f4 d3 a3 d4 f4 d3 a3 d4 f4 d3 a3 d4 f4",
      "f3 c4 f4 a4 f3 c4 f4 a4 f3 c4 f4 a4 f3 c4 f4 a4",
      "e3 b3 e4 g#4 e3 b3 e4 g#4 e3 b3 e4 g#4 e3 b3 e4 g#4",
      "a3 e4 a4 c5 a4 e4 a4 c5 a3 e4 a4 c5 a4 e4 a4 c5",
      "a3 e4 a4 c5 a4 e4 a4 c5 a3 e4 a4 c5 a4 e4 a4 c5",
      "f3 c4 f4 a4 f4 c4 f4 a4 f3 c4 f4 a4 f4 c4 f4 a4",
      "g3 d4 g4 b4 g4 d4 g4 b4 g3 d4 g4 b4 g4 d4 g4 b4",
      "a3 e4 a4 c5 a4 e4 a4 c5 a3 e4 a4 c5 a4 e4 a4 c5",
      "d3 a3 d4 f4 d4 a3 d4 f4 d3 a3 d4 f4 d4 a3 d4 f4",
      "e3 b3 e4 g#4 e4 b3 e4 g#4 e3 b3 e4 g#4 e4 b3 e4 g#4",
      "a3 e4 a4 c5 a4 e4 a4 c5 a3 e4 a4 c5 a4 e4 a4 c5",
      "f3 c4 f4 a4 f4 a4 f4 c4 f3 c4 f4 a4 f4 a4 f4 c4",
      "g3 d4 g4 b4 g4 b4 g4 d4 g3 d4 g4 b4 g4 b4 g4 d4",
      "c4 e4 g4 c5 g4 c5 g4 e4 c4 e4 g4 c5 g4 c5 g4 e4",
      "a3 e4 a4 c5 a4 c5 a4 e4 a3 e4 a4 c5 a4 c5 a4 e4",
      "f3 c4 f4 a4 f4 a4 f4 c4 f3 c4 f4 a4 f4 a4 f4 c4",
      "g3 d4 g4 b4 g4 b4 g4 d4 g3 d4 g4 b4 g4 b4 g4 d4",
      "e3 b3 e4 g#4 e4 g#4 e4 b3 e3 b3 e4 g#4 e4 g#4 e4 b3",
      "e3 b3 e4 g#4 e4 g#4 e4 b3 e3 b3 e4 g#4 e4 g#4 e4 b3",
      "d3 . a3 . d4 . f4 . d4 . a3 . d4 . a3 .",
      "d3 . a3 . d4 . f4 . d4 . a3 . d4 . a3 .",
      "a3 . e4 . a4 . c5 . a4 . e4 . a4 . e4 .",
      "a3 . e4 . a4 . c5 . a4 . e4 . a4 . e4 .",
      "f3 . c4 . f4 . a4 . f4 . c4 . f4 . c4 .",
      "g3 . d4 . g4 . b4 . g4 . d4 . g4 . d4 .",
      "e3 . b3 . e4 . g#4 . e4 . b3 . e4 . b3 .",
      "e3 . b3 . e4 . g#4 . e4 . b3 . e4 . b3 ."]
  | .lead => .tune (reed 0.055) [
      "a4 - c5 - d5 - c5 - e5 - - - - - - -",
      ". . . . . . . . d5 - c5 - b4 - g4 -",
      "a4 - c5 - d5 - c5 - f5 - - - - - - -",
      ". . . . . . . . e5 - d5 - b4 - g4 -",
      "a4 - c5 - d5 - c5 - e5 - - - c5 - e5 -",
      "f5 - - - e5 - d5 - a4 - - - . . . .",
      "c5 - - - a4 - c5 - f5 - - - c5 - a4 -",
      "e5 - - - - - - - b4 - g#4 - . . . .",
      "a4 - c5 - d5 - c5 - e5 - - - - - - -",
      ". . . . . . . . e5 - g5 - e5 - d5 -",
      "c5 - - - - - - - a4 - c5 - f5 - c5 -",
      "d5 - - - - - - - b4 - - - . . . .",
      "e5 - - - g5 - e5 - c5 - - - e5 - - -",
      "f5 - - - - - - - d5 - f5 - e5 - d5 -",
      "e5 - - - d5 - b4 - g#4 - - - b4 - - -",
      "a4 - - - - - - - . . . . . . . .",
      "f5 - - - - - - - e5 - d5 - c5 - f5 -",
      "g5 - - - - - d5 - b4 - - - . . . .",
      "e5 - - - - - - - d5 - e5 - g5 - e5 -",
      "c5 - - - - - - - a4 - - - . . . .",
      "a4 - c5 - f5 - - - e5 - f5 - a5 - - -",
      "b4 - d5 - g5 - - - d5 - - - b4 - - -",
      "e5 - - - g#4 - b4 - e5 - - - d5 - b4 -",
      "e5 - - - - - - - . . . . . . . .",
      "d5 - - - - - - - a4 - d5 - e5 - d5 -",
      "e5 - d5 - a4 - - - . . . . . . . .",
      "c5 - - - - - - - a4 - b4 - c5 - e5 -",
      "d5 - c5 - a4 - - - . . . . . . . .",
      "a4 - - - c5 - - - f5 - - - - - - -",
      "b4 - - - d5 - - - g5 - - - - - - -",
      "e5 - b4 - g#4 - b4 - e5 - b4 - e5 - - -",
      "d5 - b4 - g#4 - b4 - e5 - - - . . . ."]
  | .alarm => .loop (every := 1) (.tune (reed 0.045) ["e6 . e6 . . . . . e6 . e6 . . . . ."])

/-- 題名の曲の重なり -/
inductive NightLayer | bells | ground
instance : Listed NightLayer where
  all := #[.bells, .ground]
  complete l := by cases l <;> simp

def night : Song NightLayer := .write 84 (steps := 16) (bars := 4) fun
  | .bells => .tune (bell 0.12) [
      "a4 . e5 . c5 . e5 . b4 . e5 . a4 . . .",
      "f4 . c5 . a4 . c5 . g4 . c5 . f4 . . .",
      "c5 . g5 . e5 . g5 . d5 . g5 . c5 . . .",
      "b4 . e5 . g#4 . e5 . b4 . d5 . e5 . . ."]
  | .ground => .tune (fun hz sec => held .triangle hz sec 0.14) [
      "a2 - - - - - - - - - - - - - - -",
      "f2 - - - - - - - - - - - - - - -",
      "c3 - - - - - - - - - - - - - - -",
      "e2 - - - - - - - - - - - - - - -"]

def dirge : Song NightLayer := .write 66 (steps := 16) (bars := 4) fun
  | .bells => .tune (bell 0.13) [
      "e5 - - - c5 - - - a4 - - - - - - -",
      "d5 - - - a4 - - - f4 - - - - - - -",
      "c5 - - - a4 - - - e4 - - - - - - -",
      "b4 - - - g#4 - - - e4 - - - - - - -"]
  | .ground => .tune (fun hz sec => held .triangle hz sec 0.15) [
      "a2 - - - - - - - - - - - - - - -",
      "d2 - - - - - - - - - - - - - - -",
      "a2 - - - - - - - - - - - - - - -",
      "e2 - - - - - - - - - - - - - - -"]

def bubbles : Song Unit := .write 150 (steps := 16) (bars := 1) fun _ =>
  .beats (fun
    | 'o' => some (slide .sine 160 420 0.07 0.16)
    | 'O' => some (slide .sine 110 300 0.10 0.18)
    | _ => none) ["o..O.o...oO..o.."]

def nearPool (b : Battle) : Float :=
  let nearest := b.props.pools.foldl (fun d p => min d (p.pos.dist b.hero.pos)) 1000
  1 - (nearest - poolRadius) / 260

def fighting (b : Battle) : List Playing :=
  let hurt := b.hero.health.now.val * 3 ≤ b.hero.health.max.val
  [march.play fun
    | .drums | .bass => 1
    | .chords => if b.hero.level.val ≥ 2 then 1 else 0
    | .lead => if b.hero.level.val ≥ 4 then 1 else 0
    | .alarm => if hurt then 1 else 0,
   bubbles.play fun _ => nearPool b]

def resting : List Playing :=
  [march.play fun | .bass => 0.35 | .chords => 0.6 | .drums | .lead | .alarm => 0]

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .title _ => [night.play fun _ => 1]
  | .playing s => fighting s.battle
  | .dealing _ | .choosing _ => resting
  | .over _ => [dirge.play fun _ => 1]

plays music
end Game
