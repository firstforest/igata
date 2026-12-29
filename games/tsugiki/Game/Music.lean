import Game.World
import Game.Tuning
namespace Game
open Igata Sound

def kalimba (loud : Float) : Instrument := fun hz sec => tone .sine hz (sec + 0.35) loud ++ tone .triangle (hz * 3) 0.05 (loud * 0.25)
def bell (loud : Float) : Instrument := fun hz sec => tone .sine hz (sec + 0.5) loud ++ tone .sine (hz * 2) (sec + 0.2) (loud * 0.3)
def reed (loud : Float) : Instrument := fun hz sec => held .square hz sec loud ++ held .triangle hz sec loud
def root (loud : Float) : Instrument := fun hz sec => held .triangle hz sec loud

def kit : Char → Option Sound
  | 'k' => some (slide .sine 150 46 0.14 0.42)
  | 's' => some (slide .noise 3000 900 0.1 0.15)
  | 'h' => some (slide .noise 9000 7000 0.03 0.05)
  | 't' => some (slide .sine 420 300 0.06 0.12)
  | _ => none

/-- ランの曲の重なり -/
inductive SproutLayer | drums | bass | leaves | lead | blossoms | alarm
instance : Listed SproutLayer where
  all := #[.drums, .bass, .leaves, .lead, .blossoms, .alarm]
  complete l := by cases l <;> simp

def sprouting : Song SproutLayer := .write 134 (steps := 16) (bars := 32) fun
  | .drums => .loop (every := 4) (.beats kit [
      "k.ht.hk.k.htsth.",
      "k.ht.hk.k.htsth.",
      "k.ht.hk.k.htsth.",
      "k.ht.hk.k.s.tsts"])
  | .bass => .tune (reed 0.07) [
      "g2 . g2 . g2 . g2 g2 g2 . g2 . f2 . g2 .",
      "eb2 . eb2 . eb2 . eb2 eb2 eb2 . eb2 . c3 . eb2 .",
      "bb2 . bb2 . bb2 . bb2 bb2 bb2 . bb2 . g2 . bb2 .",
      "f2 . f2 . f2 . f2 f2 f2 . f2 . a2 . f2 .",
      "g2 . g2 . g2 . g2 g2 g2 . g2 . f2 . g2 .",
      "eb2 . eb2 . eb2 . eb2 eb2 eb2 . eb2 . bb2 . eb2 .",
      "c2 . c2 . c2 . c2 c2 c2 . c2 . eb2 . c2 .",
      "d2 . d2 . d2 . d2 d2 d2 . d2 . a2 . d2 .",
      "g2 . g2 . g2 . g2 g2 g2 . g2 . d3 . g2 .",
      "f2 . f2 . f2 . f2 f2 f2 . f2 . d2 . f2 .",
      "eb2 . eb2 . eb2 . eb2 eb2 eb2 . eb2 . c3 . eb2 .",
      "bb2 . bb2 . bb2 . bb2 bb2 bb2 . bb2 . d2 . bb2 .",
      "c2 . c2 . c2 . c2 c2 c2 . c2 . f2 . c2 .",
      "g2 . g2 . g2 . g2 g2 g2 . g2 . c2 . g2 .",
      "d2 . d2 . d2 . d2 d2 d2 . d2 . a2 . d2 .",
      "g2 . g2 . g2 . g2 g2 g2 . g2 . f2 . g2 .",
      "eb2 . eb2 eb2 bb2 . eb2 . eb2 . eb2 eb2 bb2 . g2 .",
      "f2 . f2 f2 c3 . f2 . f2 . f2 f2 c3 . a2 .",
      "g2 . g2 g2 d3 . g2 . g2 . g2 g2 d3 . f2 .",
      "g2 . g2 g2 d3 . g2 . g2 . g2 g2 d3 . f2 .",
      "eb2 . eb2 eb2 bb2 . eb2 . eb2 . eb2 eb2 bb2 . g2 .",
      "f2 . f2 f2 c3 . f2 . f2 . f2 f2 c3 . a2 .",
      "bb2 . bb2 bb2 f2 . bb2 . bb2 . bb2 bb2 f2 . c2 .",
      "d2 . d2 d2 a2 . d2 . d2 . d2 d2 a2 . a2 .",
      "c2 - - - - - . . c2 - - - g2 - . .",
      "c2 - - - - - . . c2 - - - f2 - . .",
      "g2 - - - - - . . g2 - - - d3 - . .",
      "g2 - - - - - . . g2 - - - f2 - . .",
      "eb2 - - - - - . . eb2 - - - bb2 - . .",
      "f2 - - - - - . . f2 - - - eb2 - . .",
      "d2 - - - - - . . d2 - - - a2 - . .",
      "d2 - - - - - . . d2 - - - a2 - . ."]
  | .leaves => .tune (kalimba 0.09) [
      "g3 d4 g4 bb4 d5 bb4 g4 d4 g3 d4 g4 bb4 d5 bb4 g4 d4",
      "eb3 bb3 eb4 g4 bb4 g4 eb4 bb3 eb3 bb3 eb4 g4 bb4 g4 eb4 bb3",
      "bb3 d4 f4 bb4 d5 bb4 f4 d4 bb3 d4 f4 bb4 d5 bb4 f4 d4",
      "a3 c4 f4 a4 c5 a4 f4 c4 a3 c4 f4 a4 c5 a4 f4 c4",
      "g3 d4 g4 bb4 d5 bb4 g4 d4 g3 d4 g4 bb4 d5 bb4 g4 d4",
      "eb3 bb3 eb4 g4 bb4 g4 eb4 bb3 eb3 bb3 eb4 g4 bb4 g4 eb4 bb3",
      "c4 eb4 g4 c5 eb5 c5 g4 eb4 c4 eb4 g4 c5 eb5 c5 g4 eb4",
      "d4 f#4 a4 d5 f#5 d5 a4 f#4 d4 f#4 a4 d5 f#5 d5 a4 f#4",
      "g3 d4 g4 bb4 d5 bb4 g4 d4 g3 d4 g4 bb4 d5 bb4 d5 bb4",
      "a3 c4 f4 a4 c5 a4 f4 c4 a3 c4 f4 a4 c5 a4 c5 a4",
      "eb3 bb3 eb4 g4 bb4 g4 eb4 bb3 eb3 bb3 eb4 g4 bb4 g4 bb4 g4",
      "bb3 d4 f4 bb4 d5 bb4 f4 d4 bb3 d4 f4 bb4 d5 bb4 d5 bb4",
      "c4 eb4 g4 c5 eb5 c5 g4 eb4 c4 eb4 g4 c5 eb5 c5 eb5 c5",
      "g3 d4 g4 bb4 d5 bb4 g4 d4 g3 d4 g4 bb4 d5 bb4 d5 bb4",
      "d4 f#4 a4 d5 f#5 d5 a4 f#4 d4 f#4 a4 d5 f#5 d5 f#5 d5",
      "g3 d4 g4 bb4 d5 bb4 g4 d4 g3 d4 g4 bb4 d5 bb4 d5 bb4",
      "eb3 eb4 bb3 eb4 g4 eb4 bb4 eb4 eb3 eb4 bb3 eb4 g4 eb4 bb4 eb4",
      "a3 f4 c4 f4 a4 f4 c5 f4 a3 f4 c4 f4 a4 f4 c5 f4",
      "g3 g4 d4 g4 bb4 g4 d5 g4 g3 g4 d4 g4 bb4 g4 d5 g4",
      "g3 g4 d4 g4 bb4 g4 d5 g4 g3 g4 d4 g4 bb4 g4 d5 g4",
      "eb3 eb4 bb3 eb4 g4 eb4 bb4 eb4 eb3 eb4 bb3 eb4 g4 eb4 bb4 eb4",
      "a3 f4 c4 f4 a4 f4 c5 f4 a3 f4 c4 f4 a4 f4 c5 f4",
      "bb3 f4 d4 f4 bb4 f4 d5 f4 bb3 f4 d4 f4 bb4 f4 d5 f4",
      "d4 a4 f#4 a4 d5 a4 f#5 a4 d4 a4 f#4 a4 d5 a4 f#5 a4",
      "c4 . eb4 . g4 . c5 . eb5 . c5 . g4 . eb4 .",
      "c4 . eb4 . g4 . c5 . eb5 . c5 . g4 . eb4 .",
      "g3 . d4 . g4 . bb4 . d5 . bb4 . g4 . d4 .",
      "g3 . d4 . g4 . bb4 . d5 . bb4 . g4 . d4 .",
      "eb3 . bb3 . eb4 . g4 . bb4 . g4 . eb4 . bb3 .",
      "a3 . c4 . f4 . a4 . c5 . a4 . f4 . c4 .",
      "d4 . f#4 . a4 . d5 . f#5 . d5 . a4 . f#4 .",
      "d4 . f#4 . a4 . d5 . f#5 . d5 . a4 . f#4 ."]
  | .lead => .tune (reed 0.035) [
      "g4 - bb4 - d5 - bb4 - g5 - - - - - - -",
      ". . . . . . . . g5 - f5 - eb5 - f5 -",
      "d5 - - - bb4 - - - f5 - - - - - - -",
      "a5 - f5 - c5 - - - . . . . . . . .",
      "g4 - bb4 - d5 - bb4 - g5 - - - d5 - f5 -",
      "g5 - - - eb5 - - - bb4 - - - . . . .",
      "c5 - eb5 - g5 - - - f5 - eb5 - c5 - - -",
      "d5 - - - - - - - . . . . d5 - f#5 -",
      "g5 - - - f5 - g5 - d5 - - - g5 - - -",
      "a5 - - - - - - - f5 - c5 - . . . .",
      "g5 - - - f5 - eb5 - bb4 - - - eb5 - - -",
      "f5 - - - - - - - d5 - c5 - . . . .",
      "eb5 - c5 - g4 - c5 - eb5 - - - g5 - - -",
      "d5 - c5 - bb4 - c5 - d5 - - - g5 - - -",
      "f#5 - - - a5 - - - f#5 - - - d5 - - -",
      "g5 - - - - - - - . . . . . . . .",
      "eb5 - - - - - - - g5 - f5 - eb5 - bb4 -",
      "c5 - - - - - - - f5 - - - . . . .",
      "d5 - - - - - - - bb4 - c5 - d5 - c5 -",
      "bb4 - - - - - - - g4 - - - . . . .",
      "bb4 - eb5 - g5 - - - eb5 - g5 - bb5 - - -",
      "a5 - - - f5 - - - c5 - f5 - a5 - f5 -",
      "d5 - - - f5 - - - bb4 - - - d5 - - -",
      "f#5 - - - a5 - - - . . . . . . . .",
      "g5 - - - eb5 - d5 - c5 - - - - - - -",
      ". . . . . . . . c5 - eb5 - g5 - eb5 -",
      "d5 - - - c5 - bb4 - g4 - - - - - - -",
      ". . . . . . . . bb4 - c5 - d5 - bb4 -",
      "g4 - - - bb4 - - - eb5 - - - - - - -",
      "a4 - - - c5 - - - f5 - - - - - - -",
      "f#5 - d5 - a4 - d5 - f#5 - - - a5 - - -",
      "d5 - - - - - - - . . . . . . . ."]
  | .blossoms => .tune (bell 0.06) [
      ". . . . d6 . . . . . bb5 . g5 . . .",
      ". . . . g5 . . . . . bb5 . eb6 . . .",
      ". . . . f6 . . . . . d6 . bb5 . . .",
      ". . . . c6 . . . . . a5 . f5 . . .",
      ". . . . d6 . . . . . bb5 . g5 . . .",
      ". . . . g5 . . . . . bb5 . eb6 . . .",
      ". . . . g6 . . . . . c6 . eb6 . . .",
      ". . . . f#6 . . . . . d6 . a5 . . .",
      ". . . . d6 . . . . . bb5 . g5 . . .",
      ". . . . c6 . . . . . a5 . f5 . . .",
      ". . . . g5 . . . . . bb5 . eb6 . . .",
      ". . . . f6 . . . . . d6 . bb5 . . .",
      ". . . . g6 . . . . . c6 . eb6 . . .",
      ". . . . d6 . . . . . bb5 . g5 . . .",
      ". . . . f#6 . . . . . d6 . a5 . . .",
      ". . . . d6 . . . . . bb5 . g5 . . .",
      "g5 . . . . . . . bb5 . g6 . . . . .",
      ". . . . c6 . a5 . f5 . . . . . . .",
      "d6 . . . . . . . bb5 . g5 . . . . .",
      ". . . . d6 . bb5 . g5 . . . . . . .",
      "g5 . . . . . . . bb5 . g6 . . . . .",
      ". . . . c6 . a5 . f5 . . . . . . .",
      "f6 . . . . . . . d6 . bb5 . . . . .",
      ". . . . f#6 . d6 . a5 . . . . . . .",
      ". . . . g6 . . . . . . . eb6 . c6 .",
      ". . . . g6 . . . . . . . eb6 . c6 .",
      ". . . . d6 . . . . . . . g5 . bb5 .",
      ". . . . d6 . . . . . . . g5 . bb5 .",
      ". . . . g5 . . . . . . . eb6 . bb5 .",
      ". . . . c6 . . . . . . . f5 . a5 .",
      ". . . . f#6 . . . . . . . a5 . d6 .",
      ". . . . f#6 . . . . . . . a5 . d6 ."]
  | .alarm => .loop (every := 1) (.tune (reed 0.03) ["d6 . d6 . . . . . d6 . d6 . . . . ."])

/-- 庭の曲の重なり -/
inductive GardenLayer | melody | leaves | ground
instance : Listed GardenLayer where
  all := #[.melody, .leaves, .ground]
  complete l := by cases l <;> simp

def garden : Song GardenLayer := .write 96 (steps := 12) (bars := 24) fun
  | .melody => .tune (bell 0.1) [
      "d5 - - - b4 - d5 - g5 - - -",
      "e5 - - - - - - - . . . .",
      "e5 - - - c5 - e5 - g5 - - -",
      "f#5 - - - - - - - . . . .",
      "g5 - - - d5 - - - b4 - - -",
      "d5 - - - - - f#5 - d5 - - -",
      "c5 - e5 - d5 - c5 - g4 - - -",
      "a4 - - - - - - - . . . .",
      "g4 - - - b4 - - - e5 - - -",
      "d5 - - - - - - - b4 - - -",
      "e5 - - - g5 - - - e5 - c5 -",
      "d5 - - - - - - - . . . .",
      "c5 - - - a4 - c5 - e5 - - -",
      "b4 - - - g4 - b4 - e5 - - -",
      "d5 - - - f#5 - - - a5 - - -",
      "f#5 - - - d5 - - - . . . .",
      "d5 - - - b4 - d5 - g5 - - -",
      "b5 - - - g5 - - - . . . .",
      "g5 - - - e5 - c5 - e5 - - -",
      "d5 - - - a4 - - - . . . .",
      "c5 - e5 - g5 - - - e5 - - -",
      "d5 - f#5 - a5 - - - f#5 - - -",
      "g5 - - - - - - - - - - -",
      ". . . . d5 - c5 - a4 - - -"]
  | .leaves => .tune (kalimba 0.12) [
      "g3 . b3 . d4 . g4 . d4 . b3 .",
      "e3 . b3 . e4 . g4 . e4 . b3 .",
      "c3 . g3 . c4 . e4 . c4 . g3 .",
      "d3 . a3 . d4 . f#4 . d4 . a3 .",
      "g3 . b3 . d4 . g4 . d4 . b3 .",
      "b3 . d4 . f#4 . b4 . f#4 . d4 .",
      "c3 . g3 . c4 . e4 . c4 . g3 .",
      "d3 . a3 . d4 . f#4 . d4 . a3 .",
      "e3 . . . b3 . e4 . g4 . . .",
      "b3 . d4 . f#4 . . . d4 . . .",
      "c3 . . . g3 . c4 . e4 . . .",
      "g3 . b3 . d4 . . . b3 . . .",
      "a3 . . . c4 . e4 . a4 . . .",
      "e3 . b3 . e4 . . . b3 . . .",
      "d3 . . . a3 . d4 . f#4 . . .",
      "d3 . a3 . d4 . . . a3 . . .",
      "g3 . b3 . d4 . g4 . d4 . b3 .",
      "e3 . b3 . g4 . e4 . b3 . e4 .",
      "c3 . g3 . c4 . e4 . c4 . g3 .",
      "d3 . a3 . f#4 . d4 . a3 . d4 .",
      "c3 . g3 . c4 . e4 . c4 . g3 .",
      "d3 . a3 . f#4 . d4 . a3 . d4 .",
      "g3 . b3 . d4 . g4 . d4 . b3 .",
      "d3 . a3 . f#4 . d4 . a3 . d4 ."]
  | .ground => .tune (root 0.13) [
      "g2 - - - - - - - - - - -",
      "e2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "b2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "e2 - - - - - - - - - - -",
      "b2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "e2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "e2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -"]

def fallenLeaves : Song GardenLayer := .write 66 (steps := 12) (bars := 4) fun
  | .melody => .tune (bell 0.12) [
      "d5 - - - bb4 - - - g4 - - -",
      "c5 - - - g4 - - - eb4 - - -",
      "bb4 - - - g4 - - - d4 - - -",
      "a4 - - - f#4 - - - d4 - - -"]
  | .leaves => .tune (kalimba 0.09) [
      "g3 . . . bb3 . . . d4 . . .",
      "c4 . . . eb4 . . . g4 . . .",
      "g3 . . . bb3 . . . d4 . . .",
      "d4 . . . f#4 . . . a4 . . ."]
  | .ground => .tune (root 0.13) [
      "g2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -"]

def running (b : Battle) : List Playing :=
  let after (flowers : Nat) : Float := if b.canopy.flowers ≥ flowers then 1 else 0
  let hurt := b.hero.health.now.val * 3 ≤ b.hero.health.max.val
  [sprouting.play fun
    | .drums | .bass => 1
    | .leaves => after 1
    | .lead => after 3
    | .blossoms => after 5
    | .alarm => if hurt then 1 else 0]

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .tending _ => [garden.play fun _ => 1]
  | .running r => running r.battle
  | .over _ => [fallenLeaves.play fun _ => 1]

plays music
end Game
