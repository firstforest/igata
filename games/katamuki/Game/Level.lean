import Game.Board
namespace Game
open Igata

/-- 面 -/
structure Level where
  /-- 名前 -/
  name : String
  /-- 地図の印 -/
  mark : Mark
  /-- 最短の手数 -/
  shortest : Pos
  /-- 始まりの盤 -/
  start : Puzzle

def Level.draw (name : String) (shortest : Pos) (map : List String) (readable : (Puzzle.read map).isSome := by decide +kernel) : Level :=
  { name, mark := .of map, shortest, start := (Puzzle.read map).get readable }

abbrev levelCount : Nat := 8
abbrev LevelId := Fin levelCount

def levels : Vector Level levelCount := #v[
  .draw "かたむける" 3 [
    "########",
    "#.....##",
    "#..a..##",
    "#.....##",
    "#..#A.##",
    "########"],
  .draw "まわり道" 5 [
    "########",
    "#.....##",
    "#...A.##",
    "#.....##",
    "#a.#..##",
    "########"],
  .draw "ふたつの玉" 6 [
    "########",
    "#..b#.##",
    "#.a...##",
    "#.#.AB##",
    "#.....##",
    "########"],
  .draw "落とし穴" 6 [
    "########",
    "#.xxx..#",
    "#.x#.a##",
    "#......#",
    "#.Ax...#",
    "########"],
  .draw "岩を止め木に" 7 [
    "########",
    "#.a...##",
    "#o...o##",
    "#.#A#.##",
    "#.....##",
    "########"],
  .draw "穴をうめる" 7 [
    "########",
    "#A#x..##",
    "#x...x##",
    "#.a#xo##",
    "#.o...##",
    "########"],
  .draw "せまい部屋" 12 [
    "########",
    "#..xo.##",
    "#.oBa.##",
    "#xx#..##",
    "#x.A.b##",
    "########"],
  .draw "谷をわたる" 16 [
    "########",
    "a.x.o..#",
    ".b#x#A.#",
    "..x.B..#",
    ".o.x...#",
    "########"]]

def LevelId.level (id : LevelId) : Level := levels[id]
end Game
