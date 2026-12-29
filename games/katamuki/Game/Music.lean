import Game.World
import Game.Tuning
namespace Game
open Igata Sound

def mallet (loud : Float) : Instrument := fun hz _ => tone .sine hz 0.5 loud ++ tone .triangle (hz * 4) 0.06 (loud * 0.25)
def bell (loud : Float) : Instrument := fun hz sec => tone .sine hz (sec + 0.6) loud ++ tone .sine (hz * 2) (sec + 0.2) (loud * 0.25)
def pad (loud : Float) : Instrument := fun hz sec => held .triangle hz sec loud ++ held .sine (hz * 1.5) sec (loud * 0.4)

/-- 曲の重なり -/
inductive Layer | ground | mallets | melody | sparkle
instance : Listed Layer where
  all := #[.ground, .mallets, .melody, .sparkle]
  complete l := by cases l <;> simp

def ponder : Song Layer := .write 92 (steps := 12) (bars := 32) fun
  | .ground => .tune (pad 0.13) [
      "f2 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "bb2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "bb2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "f2 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "bb2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "f2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "bb2 - - - - - - - - - - -",
      "f2 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "bb2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "a2 - - - - - - - - - - -",
      "d3 - - - - - - - - - - -",
      "g2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -",
      "f2 - - - - - - - - - - -",
      "c3 - - - - - - - - - - -"]
  | .mallets => .tune (mallet 0.14) [
      "f3 . c4 . a4 . f4 . c4 . f4 .",
      "a3 . e4 . c5 . a4 . e4 . a4 .",
      "bb3 . f4 . bb4 . d5 . bb4 . f4 .",
      "c4 . g4 . c5 . e5 . c5 . g4 .",
      "d4 . a4 . f5 . d5 . a4 . d5 .",
      "a3 . e4 . c5 . a4 . e4 . a4 .",
      "bb3 . f4 . bb4 . d5 . bb4 . f4 .",
      "c4 . g4 . c5 . e5 . c5 . g4 .",
      "f3 . c4 . a4 . f4 . c4 . f4 .",
      "a3 . e4 . c5 . a4 . e4 . a4 .",
      "bb3 . f4 . bb4 . d5 . bb4 . f4 .",
      "c4 . g4 . c5 . e5 . c5 . g4 .",
      "d4 . a4 . f5 . d5 . a4 . d5 .",
      "g3 . d4 . bb4 . g4 . d4 . g4 .",
      "c4 . g4 . c5 . e5 . c5 . g4 .",
      "f3 . c4 . f4 . a4 . f4 . c4 .",
      "d4 . . . a4 . d5 . f5 . . .",
      "a3 . e4 . a4 . . . e4 . . .",
      "bb3 . . . f4 . bb4 . d5 . . .",
      "f3 . c4 . f4 . . . c4 . . .",
      "g3 . . . d4 . g4 . bb4 . . .",
      "d4 . a4 . d5 . . . a4 . . .",
      "c4 . . . g4 . c5 . e5 . . .",
      "c4 . g4 . c5 . . . g4 . . .",
      "bb3 . f4 . bb4 . f4 . d5 . bb4 .",
      "c4 . g4 . e5 . c5 . g4 . . .",
      "a3 . e4 . a4 . e4 . c5 . a4 .",
      "d4 . a4 . f5 . d5 . a4 . . .",
      "g3 . d4 . g4 . d4 . bb4 . g4 .",
      "c4 . g4 . e5 . c5 . g4 . . .",
      "f3 . c4 . f4 . c4 . a4 . f4 .",
      "c4 . g4 . e5 . c5 . g4 . . ."]
  | .melody => .tune (bell 0.1) [
      "c5 - - - a4 - c5 - f5 - - -",
      "e5 - - - - - - - . . . .",
      "d5 - - - bb4 - d5 - f5 - - -",
      "g5 - - - - - - - e5 - c5 -",
      "f5 - - - - - d5 - a4 - - -",
      "c5 - - - e5 - - - . . . .",
      "d5 - c5 - bb4 - c5 - f4 - - -",
      "g4 - - - - - - - . . . .",
      "c5 - - - a4 - c5 - f5 - - -",
      "e5 - - - - - - - . . . .",
      "d5 - - - f5 - - - bb5 - - -",
      "g5 - - - - - - - e5 - g5 -",
      "a5 - - - f5 - - - d5 - - -",
      "bb4 - d5 - g5 - - - f5 - d5 -",
      "e5 - - - - - d5 - c5 - g4 -",
      "a4 - - - - - - - . . . .",
      "a4 - - - - - - - d5 - f5 -",
      "e5 - - - c5 - - - . . . .",
      "bb4 - - - - - - - d5 - f5 -",
      "c5 - - - a4 - - - . . . .",
      "g4 - bb4 - d5 - - - g5 - - -",
      "f5 - - - - - e5 - d5 - - -",
      "e5 - - - c5 - - - g4 - - -",
      "c5 - - - - - - - . . . .",
      "f5 - - - d5 - bb4 - d5 - - -",
      "e5 - - - - - - - c5 - - -",
      "e5 - - - c5 - a4 - c5 - - -",
      "d5 - - - - - - - a4 - - -",
      "bb4 - - - d5 - - - g5 - - -",
      "e5 - g5 - c5 - - - e5 - - -",
      "f5 - - - - - - - - - - -",
      ". . . . g4 - a4 - g4 - - -"]
  | .sparkle => .tune (bell 0.045) [
      "f5 . a5 . c6 . a5 . c6 . f6 .",
      "e5 . a5 . c6 . a5 . c6 . e6 .",
      "f5 . bb5 . d6 . bb5 . d6 . f6 .",
      "e5 . g5 . c6 . g5 . c6 . e6 .",
      "f5 . a5 . d6 . a5 . d6 . f6 .",
      "e5 . a5 . c6 . a5 . c6 . e6 .",
      "f5 . bb5 . d6 . bb5 . d6 . f6 .",
      "e5 . g5 . c6 . g5 . c6 . e6 .",
      "f5 . a5 . c6 . a5 . c6 . f6 .",
      "e5 . a5 . c6 . a5 . c6 . e6 .",
      "f5 . bb5 . d6 . bb5 . d6 . f6 .",
      "e5 . g5 . c6 . g5 . c6 . e6 .",
      "f5 . a5 . d6 . a5 . d6 . f6 .",
      "g5 . bb5 . d6 . bb5 . d6 . g6 .",
      "e5 . g5 . c6 . g5 . c6 . e6 .",
      "f5 . a5 . c6 . a5 . c6 . f6 .",
      "f5 . . . a5 . d6 . f6 . . .",
      "e5 . . . a5 . c6 . e6 . . .",
      "f5 . . . bb5 . d6 . f6 . . .",
      "f5 . . . a5 . c6 . f6 . . .",
      "g5 . . . bb5 . d6 . g6 . . .",
      "f5 . . . a5 . d6 . f6 . . .",
      "e5 . . . g5 . c6 . e6 . . .",
      "e5 . . . g5 . c6 . e6 . . .",
      "f6 . d6 . bb5 . d6 . bb5 . f5 .",
      "e6 . c6 . g5 . c6 . g5 . e5 .",
      "e6 . c6 . a5 . c6 . a5 . e5 .",
      "f6 . d6 . a5 . d6 . a5 . f5 .",
      "g6 . d6 . bb5 . d6 . bb5 . g5 .",
      "e6 . c6 . g5 . c6 . g5 . e5 .",
      "f6 . c6 . a5 . c6 . a5 . f5 .",
      "e6 . c6 . g5 . c6 . g5 . e5 ."]

def music [Tuning] (w : World) : List Playing :=
  [ponder.play fun layer => match w.phase, layer with
    | .choosing _, .ground | .choosing _, .mallets => 0.7
    | .choosing _, .melody | .choosing _, .sparkle => 0
    | .playing _, .sparkle | .settling _, .sparkle => 0
    | .playing _, _ | .settling _, _ | .cleared _, _ => 1
    | .lost _, .ground => 0.7
    | .lost _, .mallets => 0.3
    | .lost _, .melody | .lost _, .sparkle => 0]

plays music
end Game
