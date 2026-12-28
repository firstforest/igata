import Game.Kind
namespace Game
open Igata

abbrev cols : Nat := 80
abbrev rows : Nat := 45

/-- 升 -/
abbrev Spot := Igata.Spot cols rows

/-- 升の地形 -/
inductive Tile
  /-- 草地 -/
  | grass
  /-- 崖 -/
  | cliff
deriving DecidableEq

def Tile.isCliff : Tile → Bool | .grass => false | .cliff => true

/-- 初めに置く体 -/
structure Seed where
  /-- 種類 -/
  kind : Kind
  /-- 升 -/
  spot : Spot
  /-- 道をふさぐ -/
  gate : Bool

/-- 地形 -/
structure Land where
  /-- 地図の印 -/
  mark : Mark
  /-- 升目 -/
  tiles : TileMap cols rows Tile
  /-- 始まり -/
  start : Spot
  /-- 初めの体 -/
  seeds : Array Seed

namespace Land
private inductive Sign | tile (tile : Tile) | body (kind : Kind) (gate : Bool)
private def Sign.under : Sign → Tile | .tile it => it | .body .. => .grass

private def sign? : Char → Option Sign
  | '.' | 'P' => some (.tile .grass) | '#' => some (.tile .cliff)
  | 'p' => some (.body (.thing .pebble) false) | 'b' => some (.body (.thing .branch) false)
  | 'r' => some (.body (.thing .rock) false) | 'k' => some (.body (.thing .barrel) false)
  | 't' => some (.body (.thing .tree) false) | 'B' => some (.body (.thing .boulder) false)
  | 'h' => some (.body (.thing .hut) false) | 'T' => some (.body (.thing .tower) false)
  | 's' => some (.body (.foe .slime) false) | 'g' => some (.body (.foe .goblin) false)
  | 'o' => some (.body (.foe .orc) false) | 'G' => some (.body (.foe .golem) false)
  | 'D' => some (.body (.foe .dragon) false)
  | '2' => some (.body (.thing .rock) true) | '3' => some (.body (.thing .tree) true)
  | '4' => some (.body (.thing .boulder) true) | '5' => some (.body (.thing .tower) true)
  | _ => none

def read (map : List String) : Reading Land := do
  let chart ← Chart.read cols rows map
  let signs ← chart.tiles sign?
  let start ← chart.only 'P' "始まり"
  let _ ← chart.only 'D' "ドラゴン"
  let seeds := Spot.all.filterMap fun (spot : Spot) => match signs[spot] with | .body kind gate => some { kind, spot, gate : Seed } | .tile _ => none
  return { mark := .of map, tiles := { tileSize := 48, tiles := signs.map Sign.under }, start, seeds := seeds.toArray }

def draw (map : List String) (readable : (read map).sound := by read_map) : Land := (read map).get readable
end Land

def land : Land := .draw [
  "################################################################################",
  "#..................###.##.#..####....#...##..#####...###....#..###..###......#.#",
  "#.r...........................#....p...g...............#..T....................#",
  "#...............p.s...........#...........b..p.t..t....#................B......#",
  "#.........g...................#.k......................#.......B.............k.#",
  "###................s..........#....g...r..t..b.........#............k..........#",
  "###......b.....p..........g...#..................g.r...#.......................#",
  "#....p......p.........b.......##.r.g.........k.........#.................p.T...#",
  "#........p.......s.........r..#.........b.k.....r......#.......................#",
  "#...p....................s....#.....................g..##..........D.p.........#",
  "#.........b.......r...........#...g..r..g..b.r.........#.......................#",
  "#......s......b...........s...#.................k...r..#.......T...........B...#",
  "###...........................2...g......##...g........#.......................#",
  "##............................2.......t..#..k..........#....B..................#",
  "#........s.....t..............#......................t.#.............p.........#",
  "#.............................#....k...p...g...##......#...p...................#",
  "#......p......................#..........r.....#.......#.......................#",
  "#...p.............t...........#.......t............p.k.#....T...k..............#",
  "#.t...p.....T..........b...b..#..r.......p...t..t......#.T............B........#",
  "#...b.....p...................##....g..................#.......................#",
  "#.......t.....................##...............g.....t.#..................B....#",
  "##............................#........................#.......................#",
  "##..............p.......b.....############33#######################55###########",
  "#.............p...............##..................#.#.####.....................#",
  "#..s....p.....................#........................##.....T...........t....#",
  "#.......................p.....#.................o......#..t..................k.#",
  "#.............................#.t..B....B..........t...#..................G....#",
  "#.............................#.............o..........#....G........G..p......#",
  "#.....p.....p......s..o.......#...o...............p....#......B............B...#",
  "#...........................b.#........h....t.##.......#.G...........t.........#",
  "#.......p.........g...........#........................#...........G.........G.#",
  "#.....p.........G.............#.t...t.........o.h..B...#.B....k..G......T......#",
  "#..................p..........#.............h..........#.......................#",
  "#.............................#................o.......#.........G..B...p..B.p.#",
  "##......P......s...b.p........#.r....o..t........B.....#....k..................#",
  "##..........s...........p...s.#....r........o..........#.......................#",
  "#.............................#...............t..p.....4......##.B...##........#",
  "#.........p.b.....s...........##........t..k...........4......#....p.#..##.....#",
  "#.............................##..............o....k...#.......................#",
  "#...............s.........B...##...t.o.................#.....B..............B..#",
  "#...b.........................##.o......o..h.p.....p...#...............T.......#",
  "#................s............##...............B.....r.#..T......G..B..........#",
  "#.............................##..k.....B..............#.......................#",
  "#.............................#........................##......................#",
  "################################################################################"
]

abbrev SeedId := Fin land.seeds.size
def SeedId.seed (id : SeedId) : Seed := land.seeds[id]
def SeedId.regrowth (id : SeedId) : Option Pos := if id.seed.gate then none else id.seed.kind.regrowth

/-- 出どころ -/
inductive Origin
  /-- 地図の決まった所 -/
  | seed (id : SeedId)
  /-- 壊れた物から -/
  | loose
  /-- 押し寄せる群れ -/
  | horde

def Origin.seed? : Origin → Option SeedId | .seed id => some id | _ => none
def Origin.isHorde (o : Origin) : Bool := o matches .horde

/-- 場所 -/
inductive Region
  /-- 野原 -/
  | field
  /-- 森 -/
  | forest
  /-- 村 -/
  | village
  /-- 荒れ地 -/
  | waste
  /-- 巣 -/
  | nest
deriving DecidableEq

def Spot.region (s : Spot) : Region :=
  if s.x.val < 30 then .field
  else if s.x.val < 55 then if s.y.val < 22 then .forest else .village
  else if s.y.val < 22 then .nest else .waste

def regionAt (p : Vec2) : Region := Spot.region (land.tiles.under p)

def openSpots : Array Spot := Spot.all.toArray.filter fun (s : Spot) => !land.tiles[s].isCliff
def Region.spots (r : Region) : Array Spot := openSpots.filter (Spot.region · = r)

def Region.throng (r : Region) (n : Nat) : Species :=
  let k := n % 20
  match r with
  | .field => if k < 2 then .goblin else .slime
  | .forest => if k < 1 then .orc else if k < 9 then .goblin else .slime
  | .village => if k < 1 then .golem else if k < 5 then .orc else if k < 14 then .goblin else .slime
  | .waste => if k < 2 then .golem else if k < 8 then .orc else if k < 14 then .goblin else .slime
  | .nest => if k < 2 then .orc else if k < 9 then .goblin else .slime

def isCliffAt (p : Vec2) : Bool := (land.tiles.at p).isCliff

private def ringOrder : List (Int × Int) := [(0, -1), (0, 1), (-1, 0), (1, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)]

def pushOut (p : Vec2) (from_ : Vec2) (room : Float) : Vec2 :=
  let d := Vec2.dist p from_
  if d ≥ room then p else from_ + (if d > 0.001 then (p - from_) * (room / d) else ⟨room, 0⟩)

def outOfCliffs (radius : Float) (p : Vec2) : Vec2 :=
  let here := land.tiles.under p
  ringOrder.foldl (init := p) fun p (dx, dy) => match here.beside dx dy with
    | some s => if land.tiles[s].isCliff then
        let c := land.tiles.center s
        let half := land.tiles.tileSize / 2
        pushOut p ⟨max (c.x - half) (min (c.x + half) p.x), max (c.y - half) (min (c.y + half) p.y)⟩ radius
      else p
    | none => p

def stayingOut (radius : Float) (before after : Vec2) : Vec2 :=
  let after := if isCliffAt after then before else after
  let after := outOfCliffs radius after
  if isCliffAt after then before else after
end Game
