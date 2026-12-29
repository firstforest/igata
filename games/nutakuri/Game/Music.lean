import Game.World
import Game.Tuning
namespace Game
open Igata Sound

def pluck (loud : Float) : Instrument := fun hz sec => tone .triangle hz (sec + 0.08) loud
def whistle (loud : Float) : Instrument := fun hz sec => held .square hz sec loud ++ held .sine (hz * 2) sec (loud * 0.5)
def rubber (loud : Float) : Instrument := fun hz sec => slide .triangle (hz * 1.06) hz (sec + 0.03) loud

def kit : Char → Option Sound
  | 'k' => some (slide .sine 170 48 0.13 0.42)
  | 's' => some (slide .noise 2600 1100 0.09 0.15 ++ slide .triangle 260 160 0.06 0.1)
  | 'h' => some (slide .noise 8800 7200 0.025 0.05)
  | _ => none

def droplets : Char → Option Sound
  | 'o' => some (slide .sine 480 960 0.05 0.07)
  | 'O' => some (slide .sine 320 700 0.07 0.08)
  | _ => none

/-- 塗り合いの曲の重なり -/
inductive Layer | drums | droplets | bass | chords | lead
instance : Listed Layer where
  all := #[.drums, .droplets, .bass, .chords, .lead]
  complete l := by cases l <;> simp

def romp (beatsPerMinute : Pos) : Song Layer := .write beatsPerMinute (steps := 16) (bars := 32) fun
  | .drums => .loop (every := 4) (.beats kit [
      "k.h.sh.hk.k.s.hh",
      "k.h.sh.hk.k.s.hh",
      "k.h.sh.hk.k.s.hh",
      "k.h.sh.hk.kss.ss"])
  | .droplets => .loop (every := 2) (.beats droplets [
      "..o.....o..O....",
      "..o..O....o...oO"])
  | .bass => .tune (rubber 0.2) [
      "d2 . . d2 . . d3 . d2 . a2 . f#2 . a2 .",
      "g2 . . g2 . . g3 . g2 . d3 . a2 . d3 .",
      "b2 . . b2 . . b3 . b2 . f#2 . f#2 . f#2 .",
      "a2 . . a2 . . a3 . a2 . e2 . e2 . e2 .",
      "d2 . . d2 . . d3 . d2 . a2 . f#2 . a2 .",
      "g2 . . g2 . . g3 . g2 . d3 . d2 . d3 .",
      "e2 . . e2 . . e3 . a2 . . a2 . c#3 e3 .",
      "d2 . . d2 . . d3 . d2 . a2 . e2 . a2 .",
      "d2 . . d2 . . d3 . d2 . a2 . f#2 . a2 .",
      "g2 . . g2 . . g3 . g2 . d3 . a2 . d3 .",
      "b2 . . b2 . . b3 . b2 . f#2 . f#2 . f#2 .",
      "a2 . . a2 . . a3 . a2 . e2 . f#2 . e2 .",
      "g2 . . g2 . . g3 . g2 . d3 . b2 . d3 .",
      "a2 . . a2 . . a3 . a2 . e2 . e2 . e2 .",
      "d2 . . d2 . . d3 . d2 . a2 . e2 . a2 .",
      "d2 . . d2 . . d3 . d2 . a2 . a2 . a2 .",
      "b2 - . . f#2 . b2 . b3 - . . f#2 . e2 .",
      "f#2 - . . c#3 . f#2 . f#3 - . . c#3 . a2 .",
      "g2 - . . d3 . g2 . g3 - . . d3 . e2 .",
      "d2 - . . a2 . d2 . d3 - . . a2 . f#2 .",
      "e2 - . . b2 . e2 . e3 - . . b2 . a2 .",
      "b2 - . . f#2 . b2 . b3 - . . f#2 . a2 .",
      "g2 - . . d3 . g2 . g3 - . . d3 . b2 .",
      "a2 - . . e2 . a2 . a3 - . . e2 . f#2 .",
      "g2 . g2 . d3 . g2 . g3 . d3 . g2 . e2 .",
      "d2 . d2 . a2 . d2 . d3 . a2 . d2 . f#2 .",
      "e2 . e2 . b2 . e2 . e3 . b2 . e2 . a2 .",
      "b2 . b2 . f#2 . b2 . b3 . f#2 . b2 . a2 .",
      "g2 . g2 . d3 . g2 . g3 . d3 . g2 . e2 .",
      "d2 . d2 . a2 . d2 . d3 . a2 . d2 . b2 .",
      "a2 . a2 . e2 . a2 . a3 . e2 . a2 . g2 .",
      "a2 . a2 . e2 . a2 . a3 . e2 . a2 . e2 ."]
  | .chords => .tune (pluck 0.11) [
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . g4 . . . b4 . . . d5 . . b4 g4 .",
      ". . f#4 . . . b4 . . . d5 . . b4 f#4 .",
      ". . e4 . . . a4 . . . c#5 . . a4 e4 .",
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . g4 . . . b4 . . . d5 . . b4 g4 .",
      ". . g4 . . . b4 . . . c#5 . . a4 e4 .",
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . g4 . . . b4 . . . d5 . . b4 g4 .",
      ". . f#4 . . . b4 . . . d5 . . b4 f#4 .",
      ". . e4 . . . a4 . . . c#5 . . a4 e4 .",
      ". . g4 . . . b4 . . . d5 . . b4 g4 .",
      ". . e4 . . . a4 . . . c#5 . . a4 e4 .",
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . f#4 . . . a4 . . . d5 . . a4 f#4 .",
      ". . f#4 . b4 . . . . . d5 . b4 . . .",
      ". . f#4 . a4 . . . . . c#5 . a4 . . .",
      ". . g4 . b4 . . . . . d5 . b4 . . .",
      ". . f#4 . a4 . . . . . d5 . a4 . . .",
      ". . g4 . b4 . . . . . e5 . b4 . . .",
      ". . f#4 . b4 . . . . . d5 . b4 . . .",
      ". . g4 . b4 . . . . . d5 . b4 . . .",
      ". . e4 . a4 . . . . . c#5 . a4 . . .",
      ". . g4 . b4 . d5 . . . b4 . d5 . b4 .",
      ". . f#4 . a4 . d5 . . . a4 . d5 . a4 .",
      ". . g4 . b4 . e5 . . . b4 . e5 . b4 .",
      ". . f#4 . b4 . d5 . . . b4 . d5 . b4 .",
      ". . g4 . b4 . d5 . . . b4 . d5 . b4 .",
      ". . f#4 . a4 . d5 . . . a4 . d5 . a4 .",
      ". . e4 . a4 . c#5 . . . a4 . c#5 . a4 .",
      ". . e4 . a4 . c#5 . . . a4 . c#5 . a4 ."]
  | .lead => .tune (whistle 0.045) [
      "d5 . f#5 . a5 . f#5 . d5 - - - . . . .",
      "g5 . b5 . g5 . d5 . b4 - - - . . . .",
      "f#5 . d5 . b4 . d5 . f#5 - - - g5 . f#5 .",
      "e5 - - - c#5 - - - a4 - - - . . . .",
      "a5 - - - f#5 . a5 . b5 . a5 . f#5 - - -",
      "g5 . a5 . b5 - - - d5 . g5 . b5 - - -",
      "g5 . e5 . b4 . e5 . a5 . g5 . e5 . c#5 .",
      "d5 - - - - - - - . . . . . . . .",
      "d5 . f#5 . a5 . f#5 . a5 - - - . . . .",
      "b5 . a5 . g5 . d5 . g5 - - - . . . .",
      "f#5 . b5 . f#5 . d5 . b4 - - - d5 . f#5 .",
      "e5 - - - a5 - - - e5 - - - . . . .",
      "b5 - - - g5 . b5 . a5 . b5 . g5 - - -",
      "a5 - - - e5 . a5 . c#6 . a5 . e5 - - -",
      "f#5 . a5 . b5 . a5 . f#5 . e5 . d5 . f#5 .",
      "a5 - - - d5 - - - . . . . . . . .",
      "b4 - - - - - - - d5 . f#5 . b5 . f#5 .",
      "a5 - - - f#5 . c#5 . f#5 - - - . . . .",
      "g5 - - - - - - - b5 . a5 . g5 . d5 .",
      "f#5 - - - d5 . a4 . d5 - - - . . . .",
      "e5 . g5 . b5 - - - g5 . b5 . e5 - - -",
      "d5 . f#5 . b5 - - - f#5 . b5 . d5 - - -",
      "g5 - - - d5 - - - b5 - - - a5 . g5 .",
      "a5 - - - - - - - . . . . . . . .",
      "b5 . g5 . d5 . g5 . b5 - - - - - - -",
      "a5 . f#5 . d5 - - - . . . . . . . .",
      "g5 . e5 . b4 . e5 . g5 - - - - - - -",
      "f#5 . d5 . b4 - - - . . . . . . . .",
      "d5 . g5 . b5 . g5 . d6 - - - b5 - - -",
      "a5 - - - f#5 - - - d5 . f#5 . a5 . f#5 .",
      "e5 - - - a5 - - - c#6 - - - a5 . e5 .",
      "c#5 . e5 . a5 - - - . . . . a4 b4 c#5 ."]

def usual : Song Layer := romp 126
def lastSpurt : Song Layer := romp 154
def spurtSteps : Nat := 900

def underInk : Layer → Float
  | .bass => 0.9
  | .droplets => 1
  | .drums => 0.3
  | .chords => 0.35
  | .lead => 0.15

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .title _ => [usual.play fun | .bass | .chords | .droplets => 0.7 | .drums | .lead => 0]
  | .playing p =>
    let song := if p.left.val ≤ spurtSteps then lastSpurt else usual
    [song.play (if p.round.painters.mine matches .submerged _ then underInk else fun _ => 1)]
  | .closing _ => []
  | .over _ => [usual.play fun | .bass | .chords | .droplets => 0.5 | .drums | .lead => 0]

plays music
end Game
