import Game.World
import Game.Tuning
namespace Game
open Igata Sound

def plucked (hz sec loud : Float) : Sound :=
  [{ wave := .triangle, pitch := [(0, hz * 1.03), (0.03, hz), (sec, hz)], volume := [(0, 0), (0.004, loud), (sec, 0)] }]
def shamisen (loud : Float) : Instrument := fun hz sec => plucked hz (sec + 0.12) loud ++ tone .square hz 0.05 (loud * 0.35)
def horn (loud : Float) : Instrument := fun hz sec => held .square hz sec loud ++ held .triangle (hz * 2) sec (loud * 0.6)
def growl (loud : Float) : Instrument := fun hz sec => held .saw hz sec loud
def flute (loud : Float) : Instrument := fun hz sec => held .sine hz sec loud ++ held .triangle (hz * 2) sec (loud * 0.25)

def drum : Char → Option Sound
  | 'D' => some (slide .sine 130 42 0.22 0.5 ++ slide .noise 700 120 0.05 0.12)
  | 'd' => some (slide .sine 190 90 0.1 0.28)
  | 'k' => some (slide .square 900 700 0.025 0.06)
  | 's' => some (slide .noise 3000 900 0.12 0.18)
  | _ => none

def lairDrum : Char → Option Sound
  | 'D' => some (slide .sine 130 42 0.16 0.3 ++ slide .noise 700 120 0.05 0.12)
  | 'd' => some (slide .sine 190 90 0.1 0.17)
  | 's' => some (slide .noise 3000 900 0.12 0.1)
  | other => drum other

/-- 戦いの曲の重なり -/
inductive BrawlLayer | drums | bass | strings | horns | rush
instance : Listed BrawlLayer where
  all := #[.drums, .bass, .strings, .horns, .rush]
  complete l := by cases l <;> simp

def brawl : Song BrawlLayer := .write 152 (steps := 16) (bars := 32) fun
  | .drums => .beats drum [
      "D.kds.kdD.D.s.kk",
      "D.kds.kdD.D.s.dd",
      "D.kds.kdD.D.s.kk",
      "D.D.s.ddD.D.sdds",
      "D.kds.kdD.D.s.kk",
      "D.kds.kdD.D.s.dd",
      "D.kds.kdD.D.s.kk",
      "D.D.s.ddD.D.sdds",
      "D.kds.kdD.D.s.kk",
      "D.kds.kdD.D.s.dd",
      "D.kds.kdD.D.s.kk",
      "D.D.s.ddD.D.sdds",
      "D.kds.kdD.D.s.kk",
      "D.kds.kdD.D.s.dd",
      "D.kds.kdD.D.s.kk",
      "D.kds.kdk.k.s.dd",
      "D.kDs.k.D.D.s.kk",
      "D.kDs.k.D.D.s.kk",
      "D.kDs.k.D.D.s.kk",
      "D.kDs.k.D.D.s.dd",
      "D.kDs.k.D.D.s.kk",
      "D.kDs.k.D.D.s.kk",
      "D.kDs.k.D.D.s.kk",
      "D.D.s.ddD.D.sdds",
      "D...k...k...k...",
      "D...k...k...k.kk",
      "D...k...k...k...",
      "D...k...D...d.dd",
      "D..Dk.k.D..Dk.k.",
      "D..Dk.k.D..Dk.dd",
      "D.D.s.D.D.D.s.D.",
      "D.s.D.s.D.ssddss"]
  | .bass => .tune (growl 0.075) [
      "e2 . e2 e2 . e2 g2 . e2 . e2 e2 . d2 d2 .",
      "e2 . e2 e2 . e2 g2 . a2 . a2 b2 . g2 d2 .",
      "c2 . c2 c2 . c2 g2 . c2 . c2 c2 . e2 g2 .",
      "d2 . d2 d2 . d2 a2 . d2 . d2 d2 . f#2 a2 .",
      "e2 . e2 e2 . e2 g2 . e2 . e2 e2 . d2 d2 .",
      "g2 . g2 g2 . g2 d3 . g2 . g2 g2 . a2 b2 .",
      "c2 . c2 c2 . c2 g2 . a2 . a2 a2 . e2 a2 .",
      "b2 . b2 b2 . b2 f#2 . b2 . b2 b2 . a2 f#2 .",
      "e2 . e2 e2 . e2 g2 . e2 . e2 e2 . d2 d2 .",
      "e2 . e2 e2 . e2 b2 . e2 . e2 g2 . a2 b2 .",
      "c2 . c2 c2 . c2 g2 . c2 . c2 c2 . g2 c2 .",
      "d2 . d2 d2 . d2 a2 . d2 . d2 d2 . f#2 g2 .",
      "a2 . a2 a2 . a2 e2 . a2 . a2 a2 . g2 e2 .",
      "c2 . c2 c2 . c2 g2 . c2 . c2 e2 . g2 e2 .",
      "d2 . d2 d2 . d2 f#2 . d2 . d2 f#2 . a2 f#2 .",
      "e2 . e2 e2 . e2 b2 - - - . . e2 . f#2 .",
      "g2 . g2 g2 . g2 d3 . g2 . g2 g2 . d2 g2 .",
      "f#2 . f#2 f#2 . f#2 a2 . f#2 . f#2 f#2 . d2 f#2 .",
      "e2 . e2 e2 . e2 b2 . e2 . e2 e2 . d2 d2 .",
      "c2 . c2 c2 . c2 g2 . c2 . c2 e2 . g2 f#2 .",
      "g2 . g2 g2 . g2 d3 . g2 . g2 b2 . a2 g2 .",
      "f#2 . f#2 f#2 . f#2 d2 . f#2 . f#2 a2 . f#2 d2 .",
      "a2 . a2 a2 . a2 e2 . a2 . a2 c3 . a2 e2 .",
      "b2 . b2 b2 . b2 f#2 . b2 . b2 b2 . a2 f#2 .",
      "a2 - - - - - - - - - - - . . g2 .",
      "a2 - - - - - - - - - - - . . f#2 .",
      "e2 - - - - - - - - - - - . . d2 .",
      "e2 - - - - - - - e2 . e2 . d2 . d2 .",
      "c2 . . c2 . . c2 . c2 . . c2 . . c2 .",
      "d2 . . d2 . . d2 . d2 . . d2 . . d2 .",
      "b2 . b2 . b2 . b2 . b2 . b2 . b2 . b2 .",
      "b2 . b2 . b2 . b2 . b2 b2 b2 b2 a2 a2 f#2 f#2"]
  | .strings => .tune (shamisen 0.08) [
      "e4 . . . g4 . a4 . b4 . a4 . g4 g4 a4 .",
      "b4 . d5 . b4 a4 g4 . e4 - - - . . . .",
      "g4 . . . e4 . g4 . c5 . g4 . e4 g4 c5 .",
      "d5 . a4 . f#4 a4 d5 . a4 - - - . . . .",
      "e4 . . . g4 . a4 . b4 - - - d5 . b4 .",
      "d5 . b4 . g4 b4 d5 . g5 - - - d5 . b4 .",
      "c5 . g4 . e4 . g4 . a4 . c5 . e5 . c5 .",
      "b4 . f#4 . d#5 - - - b4 - - - . . . .",
      "e4 . . . b4 . a4 . g4 . a4 . b4 d5 b4 .",
      "e5 . d5 . b4 g4 a4 . b4 - - - . . . .",
      "c5 . . . g4 . e4 . g4 . c5 . d5 c5 g4 .",
      "a4 . d5 . a4 . f#4 . d4 - - - . . . .",
      "a4 . c5 . e5 - - - c5 . a4 . e4 . a4 .",
      "g4 . c5 . g4 e4 g4 . e5 - - - c5 . g4 .",
      "a4 . d5 . f#5 - - - d5 . a4 . f#4 . a4 .",
      "b4 . g4 . b4 g4 b4 . e5 - - - . . . .",
      "g4 - b4 - d5 - - - b4 - g4 . b4 . d5 .",
      "d5 - - - a4 . f#4 . a4 - - - . . . .",
      "e4 - g4 - b4 - - - g4 - e4 . g4 . b4 .",
      "c5 - - - g4 . e4 . g4 - - - . . . .",
      "d5 - b4 - g4 - - - b4 - d5 . g5 . d5 .",
      "f#5 - - - d5 . a4 . d5 - - - . . . .",
      "c5 - a4 - e4 - - - a4 . c5 . e5 . c5 .",
      "d#5 - - - b4 . f#4 . b4 . d#5 . f#5 . b4 .",
      "a3 . c4 . e4 . c4 . a4 - - - - - - -",
      ". . . . . . . . g4 . e4 . c4 . a3 .",
      "e4 . g4 . b4 . g4 . e5 - - - - - - -",
      ". . . . . . . . d5 . b4 . g4 . e4 .",
      "c4 . e4 . g4 e4 g4 . c5 - - - g4 . e4 .",
      "d4 . f#4 . a4 f#4 a4 . d5 - - - a4 . f#4 .",
      "b3 d#4 f#4 b4 f#4 d#4 b3 d#4 f#4 b4 d#5 b4 f#4 d#4 f#4 b4",
      "d#4 f#4 b4 d#5 b4 f#4 d#4 f#4 b4 d#5 f#5 d#5 b4 a4 g4 f#4"]
  | .horns => .tune (horn 0.045) [
      "e5 - g5 - a5 - g5 - b5 - - - - - - -",
      ". . . . . . . . a5 - g5 - e5 - d5 -",
      "e5 - g5 - a5 - g5 - c6 - - - - - - -",
      ". . . . . . . . b5 - a5 - f#5 - d5 -",
      "e5 - g5 - a5 - g5 - b5 - - - d6 - - -",
      "b5 - - - - - - - g5 - a5 - b5 - d6 -",
      "c6 - - - b5 - a5 - e6 - - - c6 - a5 -",
      "b5 - - - - - - - - - - - . . . .",
      "e5 - g5 - a5 - g5 - b5 - - - - - - -",
      ". . . . . . . . d6 - b5 - a5 - g5 -",
      "e5 - g5 - a5 - g5 - c6 - - - - - - -",
      ". . . . . . . . a5 - f#5 - a5 - d6 -",
      "c6 - - - - - - - a5 - c6 - b5 - a5 -",
      "g5 - - - - - - - e5 - g5 - c6 - g5 -",
      "a5 - f#5 - a5 - b5 - d6 - - - a5 - - -",
      "b5 - - - - - - - . . . . . . . .",
      "d6 - - - - - - - b5 - - - g5 - - -",
      "a5 - - - - - - - . . . . . . . .",
      "g5 - - - - - - - b5 - - - e5 - - -",
      "g5 - - - - - - - . . . . . . . .",
      "d6 - - - - - - - b5 - d6 - b5 - g5 -",
      "f#5 - - - - - - - a5 - - - d6 - - -",
      "c6 - - - b5 - a5 - c6 - - - a5 - - -",
      "b5 - - - - - - - . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      ". . . . . . . . . . . . . . . .",
      "c5 - e5 - g5 - - - - - - - . . . .",
      "d5 - f#5 - a5 - - - - - - - . . . .",
      "f#5 - - - - - - - b5 - - - - - - -",
      "d#6 - - - - - - - b5 - a5 - f#5 - d#5 -"]
  | .rush => .tune (shamisen 0.045) [
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 a6 f#6 d6 f#6 a6 f#6 a6 f#6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 a6 c7 a6 e6 a6 c7 a6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 a6 f#6 d6 f#6 a6 f#6 a6 f#6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6",
      "e6 g6 b6 g6 e6 g6 b6 g6 b6 g6 e6 g6 b6 g6 b6 g6",
      "d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 c7 g6 e6 g6 c7 g6 c7 g6",
      "d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6 d6 g6 b6 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 b6 g6 e6 g6 b6 g6 b6 g6 e6 g6 b6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6 d6 f#6 a6 f#6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 d#6 f#6 b6 f#6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6"]

/-- ドラゴンの曲の重なり -/
inductive LairLayer | drums | bass | horns | rush
instance : Listed LairLayer where
  all := #[.drums, .bass, .horns, .rush]
  complete l := by cases l <;> simp

def lair : Song LairLayer := .write 168 (steps := 16) (bars := 16) fun
  | .drums => .beats lairDrum [
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D..DD.D.sdsdssss",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.dsD.dDssss",
      "D..ds..dD..ds.dd",
      "D..ds..dD..ds.dd",
      "D..ds..dD..ds.dd",
      "D..ds..dD..Dsdsd",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D.dDs.d.D.dDs.dd",
      "D..DD.D.sdsdssss"]
  | .bass => .tune (growl 0.08) [
      "e2 e2 . e2 e2 . f2 . e2 e2 . e2 e2 . f2 g2",
      "e2 e2 . e2 e2 . f2 . e2 e2 . e2 e2 . e2 d2",
      "c2 c2 . c2 c2 . d2 . c2 c2 . c2 c2 . d2 e2",
      "b2 b2 . b2 b2 . c3 . b2 b2 . b2 a2 . f#2 d#2",
      "e2 e2 . e2 e2 . f2 . e2 e2 . e2 e2 . f2 g2",
      "f2 f2 . f2 f2 . g2 . f2 f2 . f2 f2 . e2 g2",
      "a2 a2 . a2 a2 . b2 . a2 a2 . a2 a2 . g2 a2",
      "b2 b2 . b2 b2 . c3 . b2 b2 . b2 a2 . f#2 g2",
      "a2 a2 . a2 a2 . e2 . a2 a2 . a2 a2 . g2 g2",
      "f2 f2 . f2 f2 . c3 . f2 f2 . f2 f2 . e2 d2",
      "c2 c2 . c2 c2 . g2 . c2 c2 . c2 c2 . d2 f2",
      "g2 g2 . g2 g2 . d2 . g2 g2 . g2 g2 . a2 g2",
      "f2 f2 . f2 f2 . g2 . f2 f2 . f2 f2 . g2 f2",
      "e2 e2 . e2 e2 . f2 . e2 e2 . e2 e2 . g2 a2",
      "a2 a2 . a2 a2 . b2 . a2 a2 . a2 a2 . b2 c3",
      "b2 b2 . b2 b2 . c3 . b2 b2 . b2 a2 . f#2 d#2"]
  | .horns => .tune (horn 0.05) [
      "e5 - f5 - e5 - b4 - e5 - - - - - - -",
      ". . . . . . . . g5 - f5 - e5 - d5 -",
      "c5 - e5 - g5 - e5 - c6 - - - - - - -",
      ". . . . . . . . b5 - a5 - f#5 - d#5 -",
      "e5 - f5 - e5 - b4 - g5 - - - b5 - - -",
      "a5 - - - - - - - f5 - g5 - a5 - c6 -",
      "e6 - - - c6 - a5 - b5 - a5 - c6 - a5 -",
      "b5 - - - - - - - - - - - . . . .",
      "c6 - - - - - - - a5 - - - e5 - - -",
      "a5 - - - - - - - . . . . . . . .",
      "g5 - - - - - - - e5 - - - c5 - - -",
      "d5 - - - - - - - . . . . b4 - d5 -",
      "f5 - a5 - f5 - c5 - a5 - - - - - - -",
      ". . . . . . . . b5 - g5 - e5 - g5 -",
      "a5 - c6 - b5 - a5 - c6 - - - a5 - c6 -",
      "b5 - - - f#5 - - - d#5 - - - . . b4 d#5"]
  | .rush => .tune (shamisen 0.05) [
      "e6 b5 f6 b5 e6 b5 e6 b5 e6 g6 e6 b5 e6 g6 b6 g6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6",
      "e6 b5 f6 b5 e6 b5 e6 b5 e6 g6 e6 b5 e6 g6 b6 g6",
      "f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6",
      "e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6 e6 g6 c7 g6",
      "d6 g6 b6 g6 d6 g6 b6 g6 b6 g6 d6 g6 b6 g6 b6 g6",
      "f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6 f6 a6 c7 a6",
      "e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6 e6 g6 b6 g6",
      "e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6 e6 a6 c7 a6",
      "d#6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6 d#6 f#6 b6 f#6 b6 f#6"]

/-- 静かな曲の重なり -/
inductive CalmLayer | melody | ground
instance : Listed CalmLayer where
  all := #[.melody, .ground]
  complete l := by cases l <;> simp

def morning : Song CalmLayer := .write 96 (steps := 16) (bars := 4) fun
  | .melody => .tune (shamisen 0.12) [
      "e4 . . g4 . . b4 . a4 . g4 . e4 . . .",
      "c4 . . e4 . . g4 . a4 . g4 . e4 . . .",
      "g4 . . b4 . . d5 . b4 . a4 . g4 . . .",
      "a4 . . f#4 . . d4 . f#4 . a4 . b4 . . ."]
  | .ground => .tune (flute 0.1) [
      "e3 - - - - - - - - - - - - - - -",
      "c3 - - - - - - - - - - - - - - -",
      "g3 - - - - - - - - - - - - - - -",
      "d3 - - - - - - - - - - - - - - -"]

def defeat : Song CalmLayer := .write 66 (steps := 16) (bars := 4) fun
  | .melody => .tune (flute 0.12) [
      "b4 - - - g4 - - - e4 - - - - - - -",
      "a4 - - - e4 - - - c4 - - - - - - -",
      "g4 - - - e4 - - - b3 - - - - - - -",
      "f#4 - - - d#4 - - - b3 - - - - - - -"]
  | .ground => .tune (flute 0.1) [
      "e3 - - - - - - - - - - - - - - -",
      "a2 - - - - - - - - - - - - - - -",
      "e3 - - - - - - - - - - - - - - -",
      "b2 - - - - - - - - - - - - - - -"]

def Effects.streak (fx : Effects) : Nat := (fx.spree.map (·.count)).getD 0

def Body.isRousedDragon : Body names → Bool
  | .prowling p => p.species = .dragon && !(p.mind matches .idle _)
  | .held h => h.cargo.kind = .foe .dragon
  | .flying f => f.kind = .foe .dragon
  | .lying _ | .broken _ => false

def fighting (b : Battle) (fx : Effects) : List Playing :=
  let rushing : Float := if fx.streak ≥ 30 then 1 else 0
  if b.bodies.any Body.isRousedDragon then [lair.play fun | .rush => rushing | .drums | .bass | .horns => 1]
  else [brawl.play fun
    | .drums | .bass | .strings => 1
    | .horns => match b.hero.level.val with | 1 => 0 | 2 => 0.5 | _ => 1
    | .rush => rushing]

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .title _ => [morning.play fun _ => 1]
  | .playing p => fighting p.battle w.effects
  | .settling _ => []
  | .over o => match o.verdict with
    | .won => [brawl.play fun | .strings | .horns => 0.8 | .bass => 0.5 | .drums | .rush => 0]
    | .lost => [defeat.play fun _ => 1]

plays music
end Game
