import Game.World
import Game.Tuning
namespace Game
open Igata Sound

def rubber (loud : Float) : Instrument := fun hz sec => slide .triangle (hz * 1.08) hz (sec + 0.05) loud
def pluck (loud : Float) : Instrument := fun hz sec => tone .triangle hz (sec + 0.1) loud
def whistle (loud : Float) : Instrument := fun hz sec => held .square hz sec loud ++ held .sine (hz * 2) sec (loud * 0.4)
def ocarina (loud : Float) : Instrument := fun hz sec => held .sine hz sec loud ++ held .triangle (hz * 2) sec (loud * 0.2)

def kit : Char → Option Sound
  | 'k' => some (slide .sine 160 50 0.13 0.4)
  | 's' => some (slide .noise 2800 1000 0.09 0.14)
  | 'h' => some (slide .noise 9000 7200 0.025 0.05)
  | 'o' => some (slide .sine 300 620 0.07 0.12)
  | _ => none

/-- 曲の重なり -/
inductive Layer | drums | bass | chords | lead
instance : Listed Layer where
  all := #[.drums, .bass, .chords, .lead]
  complete l := by cases l <;> simp

def hill : Song Layer := .write 132 (steps := 16) (bars := 24) fun
  | .drums => .loop (every := 4) (.beats kit [
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.k.s.h.",
      "k.h.s.h.k.o.s.oo"])
  | .bass => .tune (rubber 0.2) [
      "c2 . . c3 . . g2 . c2 . . c3 . . g2 .",
      "f2 . . f3 . . c3 . f2 . . f3 . . c3 .",
      "c2 . . c3 . . g2 . c2 . . c3 . . g2 .",
      "g2 . . g3 . . d3 . g2 . . g3 . d3 b2 .",
      "a2 . . a3 . . e3 . a2 . . a3 . . e3 .",
      "f2 . . f3 . . c3 . f2 . . f3 . . c3 .",
      "g2 . . g3 . . d3 . g2 . . g3 . . d3 .",
      "c2 . . c3 . . g2 . c2 . . c3 . g2 g2 .",
      "a2 - . . e3 - . . a2 - . . e3 - d2 .",
      "e2 - . . b2 - . . e2 - . . b2 - g2 .",
      "f2 - . . c3 - . . f2 - . . c3 - d2 .",
      "c2 - . . g2 - . . c2 - . . g2 - e2 .",
      "d2 - . . a2 - . . d2 - . . a2 - g2 .",
      "f2 - . . c3 - . . f2 - . . c3 - a2 .",
      "g2 - . . d3 - . . g2 - . . d3 - f2 .",
      "g2 - . . d3 - . . g2 - . . d3 - d2 .",
      "c2 . . c3 . . g2 . c2 . . c3 . . g2 .",
      "f2 . . f3 . . c3 . f2 . . f3 . . c3 .",
      "a2 . . a3 . . e3 . a2 . . a3 . . e3 .",
      "g2 . . g3 . . d3 . g2 . . g3 . d3 e2 .",
      "f2 . . f3 . . c3 . f2 . . f3 . . c3 .",
      "g2 . . g3 . . d3 . g2 . . g3 . . d3 .",
      "c2 . . c3 . . g2 . c2 . . c3 . . g2 .",
      "g2 . . g3 . . d3 . g2 . . g3 . d3 b2 ."]
  | .chords => .tune (pluck 0.11) [
      ". . e4 . . . g4 . . . c5 . . . g4 .",
      ". . f4 . . . a4 . . . c5 . . . a4 .",
      ". . e4 . . . g4 . . . c5 . . . g4 .",
      ". . d4 . . . g4 . . . b4 . . . g4 .",
      ". . e4 . . . a4 . . . c5 . . . a4 .",
      ". . f4 . . . a4 . . . c5 . . . a4 .",
      ". . d4 . . . g4 . . . b4 . . . g4 .",
      ". . e4 . . . g4 . . . c5 . . . g4 .",
      ". . e4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . e4 . g4 . b4 . . . g4 . b4 . g4 .",
      ". . f4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . e4 . g4 . c5 . . . g4 . c5 . g4 .",
      ". . f4 . a4 . d5 . . . a4 . d5 . a4 .",
      ". . f4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . d4 . g4 . b4 . . . g4 . b4 . g4 .",
      ". . d4 . g4 . b4 . . . g4 . b4 . g4 .",
      ". . e4 . . . c5 . . . g4 . . . c5 .",
      ". . f4 . . . a4 . . . c5 . . . a4 .",
      ". . e4 . . . c5 . . . a4 . . . c5 .",
      ". . d4 . . . g4 . . . b4 . . . g4 .",
      ". . f4 . . . c5 . . . a4 . . . c5 .",
      ". . d4 . . . g4 . . . b4 . . . g4 .",
      ". . e4 . . . c5 . . . g4 . . . c5 .",
      ". . d4 . . . g4 . . . b4 . . . g4 ."]
  | .lead => .tune (whistle 0.045) [
      "e5 . g5 . c6 . g5 . e5 - - - . . . .",
      "f5 . a5 . c6 . a5 . f5 - - - . . . .",
      "e5 . g5 . c6 - - - d6 . c6 . g5 - - -",
      "b5 . a5 . g5 - - - d5 - - - . . . .",
      "c6 - - - b5 . a5 . e5 - - - a5 - - -",
      "a5 - - - c6 . a5 . f5 - - - . . . .",
      "b5 - - - a5 . g5 . d5 . g5 . b5 . d6 .",
      "c6 - - - - - - - . . . . . . . .",
      "a5 - - - - - - - c6 . b5 . a5 . e5 .",
      "g5 - - - - - - - e5 - - - . . . .",
      "f5 - - - - - - - a5 . g5 . f5 . c5 .",
      "e5 - - - - - - - g5 - - - . . . .",
      "d5 . f5 . a5 - - - f5 . a5 . d6 - - -",
      "c6 . a5 . f5 - - - a5 - - - . . . .",
      "d5 . g5 . b5 . g5 . d6 - - - b5 . g5 .",
      "b5 - - - g5 - - - . . . . . . . .",
      "e5 . g5 . c6 . g5 . c6 - - - . . . .",
      "c6 . a5 . f5 . a5 . c6 - - - . . . .",
      "a5 . c6 . e6 - - - d6 . c6 . a5 - - -",
      "g5 - - - b5 . d6 . b5 - - - . . . .",
      "a5 . f5 . a5 . c6 . a5 - - - f5 - - -",
      "b5 . g5 . b5 . d6 . b5 - - - g5 - - -",
      "c6 - - - g5 . e5 . g5 . a5 . b5 . g5 .",
      "d6 - - - b5 - - - . . . . . . . ."]

def valley : Song Layer := .write 112 (steps := 16) (bars := 24) fun
  | .drums => .loop (every := 2) (.beats kit [
      "k..ho..hk.h.s..h",
      "k..ho..hk.h.s.oo"])
  | .bass => .tune (rubber 0.2) [
      "d2 . . d2 . . a2 . d2 . . f2 . . a2 .",
      "d2 . . d2 . . a2 . d2 . . f2 . . a2 .",
      "g2 . . g2 . . d3 . g2 . . b2 . . d3 .",
      "g2 . . g2 . . d3 . g2 . . b2 . . d3 .",
      "bb2 . . bb2 . . f2 . bb2 . . d3 . . f2 .",
      "c2 . . c2 . . g2 . c2 . . e2 . . g2 .",
      "d2 . . d2 . . a2 . d2 . . f2 . . a2 .",
      "a2 . . a2 . . e2 . a2 . . c#3 . . e2 .",
      "f2 - . . a2 - . . c3 - . . a2 - d2 .",
      "c2 - . . e2 - . . g2 - . . e2 - e2 .",
      "d2 - . . f2 - . . a2 - . . f2 - g2 .",
      "a2 - . . c3 - . . e2 - . . c3 - c3 .",
      "bb2 - . . d3 - . . f2 - . . d3 - g2 .",
      "f2 - . . a2 - . . c3 - . . a2 - a2 .",
      "g2 - . . b2 - . . d3 - . . b2 - b2 .",
      "a2 - . . c#3 - . . e2 - . . c#3 - e2 .",
      "d2 . . d2 . . a2 . d2 . . f2 . . a2 .",
      "c2 . . c2 . . g2 . c2 . . e2 . . g2 .",
      "bb2 . . bb2 . . f2 . bb2 . . d3 . . f2 .",
      "c2 . . c2 . . g2 . c2 . . e2 . . g2 .",
      "d2 . . d2 . . a2 . d2 . . f2 . . a2 .",
      "g2 . . g2 . . d3 . g2 . . b2 . . d3 .",
      "a2 . . a2 . . e2 . a2 . . c#3 . . e2 .",
      "a2 . . a2 . . e2 . a2 . . c#3 . . e2 ."]
  | .chords => .tune (pluck 0.12) [
      ". . f4 . . a4 . . d5 . . a4 . . f4 .",
      ". . f4 . . a4 . . d5 . . a4 . . f4 .",
      ". . g4 . . b4 . . d5 . . b4 . . g4 .",
      ". . g4 . . b4 . . d5 . . b4 . . g4 .",
      ". . f4 . . bb4 . . d5 . . bb4 . . f4 .",
      ". . e4 . . g4 . . c5 . . g4 . . e4 .",
      ". . f4 . . a4 . . d5 . . a4 . . f4 .",
      ". . e4 . . a4 . . c#5 . . a4 . . e4 .",
      ". . f4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . e4 . g4 . c5 . . . g4 . c5 . g4 .",
      ". . f4 . a4 . d5 . . . a4 . d5 . a4 .",
      ". . e4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . f4 . bb4 . d5 . . . bb4 . d5 . bb4 .",
      ". . f4 . a4 . c5 . . . a4 . c5 . a4 .",
      ". . g4 . b4 . d5 . . . b4 . d5 . b4 .",
      ". . e4 . a4 . c#5 . . . a4 . c#5 . a4 .",
      ". . f4 . . a4 . . d5 . . a4 . . d5 .",
      ". . e4 . . g4 . . c5 . . g4 . . c5 .",
      ". . f4 . . bb4 . . d5 . . bb4 . . d5 .",
      ". . e4 . . g4 . . c5 . . g4 . . c5 .",
      ". . f4 . . a4 . . d5 . . a4 . . d5 .",
      ". . g4 . . b4 . . d5 . . b4 . . d5 .",
      ". . e4 . . a4 . . c#5 . . a4 . . c#5 .",
      ". . e4 . . a4 . . c#5 . . a4 . . c#5 ."]
  | .lead => .tune (ocarina 0.1) [
      "d5 - - - a4 . d5 . f5 - - - - - - -",
      "e5 . d5 . a4 - - - . . . . . . . .",
      "d5 - - - b4 . d5 . g5 - - - - - - -",
      "f5 . d5 . b4 - - - . . . . . . . .",
      "d5 - - - f5 - - - bb5 - - - a5 . f5 .",
      "g5 - - - e5 - - - c5 - - - . . . .",
      "a5 - - - f5 . d5 . f5 - - - e5 . d5 .",
      "c#5 - - - - - - - e5 . a4 . . . . .",
      "f5 - - - - - - - c5 . f5 . a5 . f5 .",
      "g5 - - - - - e5 . c5 - - - . . . .",
      "a5 - - - - - - - g5 . f5 . d5 . f5 .",
      "e5 - - - - - c5 . a4 - - - . . . .",
      "bb4 . d5 . f5 . d5 . bb5 - - - a5 - f5 -",
      "a5 - - - c5 . f5 . a5 - - - . . . .",
      "b5 - - - g5 . d5 . g5 . a5 . b5 - - -",
      "a5 - - - - - - - . . . . . . . .",
      "d5 - - - a4 . d5 . f5 - - - - - - -",
      "e5 . g5 . e5 - - - . . . . . . . .",
      "f5 - - - d5 . f5 . bb5 - - - - - - -",
      "a5 . g5 . e5 - - - . . . . . . . .",
      "f5 . a5 . d6 - - - a5 - - - f5 . a5 .",
      "b5 - - - a5 . g5 . d5 - - - g5 - - -",
      "a5 - - - e5 . c#5 . e5 - - - c#5 . a4 .",
      "c#5 - - - - - - - . . . . a4 . c#5 ."]

def treetops : Song Layer := .write 144 (steps := 16) (bars := 24) fun
  | .drums => .loop (every := 4) (.beats kit [
      "k.h.h.h.s.h.h.k.",
      "k.h.h.h.s.h.k.h.",
      "k.h.h.h.s.h.h.k.",
      "k.h.h.h.s.h.ssoo"])
  | .bass => .tune (rubber 0.18) [
      "d2 . d3 . a2 . d3 . d2 . d3 . a2 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . c#3 .",
      "b2 . b3 . f#3 . b3 . b2 . b3 . f#3 . a2 .",
      "g2 . g3 . d3 . g3 . g2 . g3 . d3 . e2 .",
      "d2 . d3 . a2 . d3 . d2 . d3 . a2 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . f#2 .",
      "g2 . g3 . d3 . g3 . g2 . g3 . d3 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . c#3 .",
      "b2 - . . f#3 - . . b3 - . . f#3 - . .",
      "f#2 - . . c#3 - . . f#3 - . . c#3 - . .",
      "g2 - . . d3 - . . g3 - . . d3 - . .",
      "d2 - . . a2 - . . d3 - . . a2 - . .",
      "e2 - . . b2 - . . e3 - . . b2 - . .",
      "b2 - . . f#3 - . . b3 - . . f#3 - . .",
      "a2 - . . e3 - . . a3 - . . e3 - . .",
      "a2 - . . e3 - . . a3 - . . e3 - . .",
      "d2 . d3 . a2 . d3 . d2 . d3 . a2 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . f#2 .",
      "g2 . g3 . d3 . g3 . g2 . g3 . d3 . e2 .",
      "d2 . d3 . a2 . d3 . d2 . d3 . a2 . f#2 .",
      "g2 . g3 . d3 . g3 . g2 . g3 . d3 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . e2 .",
      "d2 . d3 . a2 . d3 . d2 . d3 . a2 . b2 .",
      "a2 . a3 . e3 . a3 . a2 . a3 . e3 . e2 ."]
  | .chords => .tune (pluck 0.09) [
      "d4 . f#4 a4 . d5 . a4 d4 . f#4 a4 . d5 . a4",
      "c#4 . e4 a4 . c#5 . a4 c#4 . e4 a4 . c#5 . a4",
      "d4 . f#4 b4 . d5 . b4 d4 . f#4 b4 . d5 . b4",
      "d4 . g4 b4 . d5 . b4 d4 . g4 b4 . d5 . b4",
      "d4 . f#4 a4 . d5 . a4 d4 . f#4 a4 . d5 . a4",
      "c#4 . e4 a4 . c#5 . a4 c#4 . e4 a4 . c#5 . a4",
      "d4 . g4 b4 . d5 . b4 d4 . g4 b4 . d5 . b4",
      "c#4 . e4 a4 . c#5 . a4 c#4 . e4 a4 . c#5 . a4",
      "d4 . f#4 . b4 . d5 . b4 . f#4 . b4 . f#4 .",
      "c#4 . f#4 . a4 . c#5 . a4 . f#4 . a4 . f#4 .",
      "d4 . g4 . b4 . d5 . b4 . g4 . b4 . g4 .",
      "d4 . f#4 . a4 . d5 . a4 . f#4 . a4 . f#4 .",
      "e4 . g4 . b4 . e5 . b4 . g4 . b4 . g4 .",
      "d4 . f#4 . b4 . d5 . b4 . f#4 . b4 . f#4 .",
      "c#4 . e4 . a4 . c#5 . a4 . e4 . a4 . e4 .",
      "c#4 . e4 . a4 . c#5 . a4 . e4 . a4 . e4 .",
      "d4 . f#4 a4 . d5 . a4 d4 . f#4 a4 . d5 . a4",
      "c#4 . e4 a4 . c#5 . a4 e4 . a4 . c#5 . a4 .",
      "d4 . g4 b4 . d5 . b4 d4 . g4 b4 . d5 . b4",
      "d4 . f#4 a4 . d5 . a4 f#4 . a4 . d5 . a4 .",
      "d4 . g4 b4 . d5 . b4 d4 . g4 b4 . d5 . b4",
      "c#4 . e4 a4 . c#5 . a4 e4 . a4 . c#5 . a4 .",
      "d4 . f#4 a4 . d5 . a4 d4 . f#4 a4 . d5 . a4",
      "c#4 . e4 a4 . c#5 . a4 e4 . a4 . c#5 . a4 ."]
  | .lead => .tune (ocarina 0.1) [
      "f#5 - - - a5 - - - d6 - - - - - - -",
      "c#6 - b5 - a5 - - - e5 - - - . . . .",
      "d5 - - - f#5 - - - b5 - - - - - - -",
      "a5 - g5 - d5 - - - g5 - - - . . . .",
      "f#5 - a5 - d6 - - - e6 - d6 - a5 - - -",
      "c#6 - - - - - - - a5 - - - e5 - - -",
      "b5 - a5 - g5 - - - b5 - - - d6 - - -",
      "c#6 - - - - - - - . . . . . . . .",
      "b5 - - - - - - - f#5 - b5 - d6 - b5 -",
      "c#6 - - - a5 - - - f#5 - - - . . . .",
      "b5 - - - - - - - g5 - b5 - d6 - b5 -",
      "a5 - - - f#5 - - - d5 - - - . . . .",
      "e5 - g5 - b5 - - - g5 - b5 - e6 - - -",
      "d6 - - - b5 - - - f#5 - - - b5 - - -",
      "a5 - - - c#6 - - - e6 - - - c#6 - a5 -",
      "c#6 - - - a5 - - - . . . . . . . .",
      "f#5 - - - a5 - - - d6 - - - f#6 - - -",
      "e6 - - - - - - - c#6 - a5 - . . . .",
      "d6 - - - b5 - - - g5 - - - b5 - - -",
      "a5 - - - - - - - f#5 - d5 - . . . .",
      "g5 - b5 - d6 - - - b5 - - - g5 - - -",
      "a5 - c#6 - e6 - - - c#6 - - - a5 - - -",
      "d6 - - - - - - - - - - - . . . .",
      ". . . . . . . . e5 - a5 - c#6 - a5 -"]

def songs : Vector (Song Layer) courseCount := #v[hill, valley, treetops]
def CourseId.song (id : CourseId) : Song Layer := songs[id]

def resting : Layer → Float | .bass => 0.5 | .chords => 0.8 | .drums | .lead => 0
def dazed : Layer → Float | .bass => 0.5 | .drums | .chords | .lead => 0

def music [Tuning] (w : World) : List Playing :=
  match w.phase with
  | .choosing c => [c.focus.song.play resting]
  | .playing p => [p.trip.course.song.play fun _ => 1]
  | .fainted f => [f.trip.course.song.play dazed]
  | .arrived a => [a.trip.course.song.play dazed]
  | .cleared c => [c.course.song.play resting]

plays music
end Game
