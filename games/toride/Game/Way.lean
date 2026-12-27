import Game.Land
namespace Game
open Igata

/-- 行き先と道 -/
structure Way where
  private mk ::
  /-- 行き先 -/
  goal : Vec2
  /-- 升ごとの次の升 -/
  next : Vector (Option Tile) tileCount

instance : Repr Way := ⟨fun w _ => repr w.goal⟩

namespace Way
private def straight : Nat := 5
private def diagonal : Nat := 7

private def neighbors (t : Tile) : List (Tile × Nat) :=
  let open? (dx dy : Int) : Option Tile := (t.beside dx dy).filter (·.isOpen)
  let sides := [(1, 0), (-1, 0), (0, 1), (0, -1)].filterMap fun (dx, dy) => (open? dx dy).map (·, straight)
  let corners := [(1, 1), (-1, 1), (1, -1), (-1, -1)].filterMap fun (dx, dy) => do
    guard ((open? dx 0).isSome && (open? 0 dy).isSome)
    return (← open? dx dy, diagonal)
  sides ++ corners

private def openTiles : Vector (List (Tile × Nat)) tileCount :=
  Tile.all.foldl (init := .replicate tileCount []) fun v t => v.set t.index (neighbors t)

private structure Search where
  cost : Vector (Option Nat) tileCount
  next : Vector (Option Tile) tileCount
  waiting : Vector (Array Tile) 8

private def Search.visit (s : Search) (now : Nat) (t : Tile) : Search :=
  if s.cost[t.index] != some now then s else
    openTiles[t.index].foldl (init := s) fun s (n, d) =>
      let cost := now + d
      if s.cost[n.index].any (· ≤ cost) then s else
        let slot : Fin 8 := ⟨cost % 8, Nat.mod_lt _ (by decide)⟩
        { cost := s.cost.set n.index (some cost), next := s.next.set n.index (some t), waiting := s.waiting.modify slot (·.push n) }

private def search (goal : Tile) : Search := Id.run do
  let mut s : Search := {
    cost := (Vector.replicate tileCount none).set goal.index (some 0), next := .replicate tileCount none
    waiting := (Vector.replicate 8 #[]).set 0 #[goal] }
  let mut quiet := 0
  for now in [0:diagonal * tileCount] do
    let slot : Fin 8 := ⟨now % 8, Nat.mod_lt _ (by decide)⟩
    let here := s.waiting[slot]
    if here.isEmpty then
      quiet := quiet + 1
      if quiet = 8 then return s
    else
      quiet := 0
      s := here.foldl (·.visit now) { s with waiting := s.waiting.set slot #[] }
  return s

private def nearestOpen (p : Vec2) : Vec2 :=
  if (Tile.under p).isOpen then p else
    (Tile.all.filter (·.isOpen)).foldl (init := keepPlace .mine) fun best t =>
      if Vec2.dist2 p t.center < Vec2.dist2 p best then t.center else best

def to (place : Vec2) : Way :=
  let goal := nearestOpen place
  { goal, next := (search (Tile.under goal)).next }

def connects (w : Way) (t : Tile) : Bool := t = Tile.under w.goal || w.next[t.index].isSome

def heading (w : @& Way) (p : Vec2) : Vec2 := go 5 (Tile.under p) p
where
  go : Nat → Tile → Vec2 → Vec2
    | 0, _, best => best
    | ahead + 1, t, best =>
      let (place, further) := match w.next[t.index] with
        | some n => (n.center, some n)
        | none => (w.goal, none)
      if ahead < 4 && !clearBetween p place then best
      else match further with | some n => go ahead n place | none => place
end Way

def roadHome : Side → Way
  | .mine => mine
  | .theirs => theirs
where
  mine : Way := .to (keepPlace .mine)
  theirs : Way := .to (keepPlace .theirs)

private def roadsToOres : Vector Way (2 * oresPerSide) := .ofFn fun i =>
  .to (OreId.place (if h : i.val < oresPerSide then { side := .mine, number := ⟨i.val, h⟩ } else { side := .theirs, number := ⟨i.val - oresPerSide, by omega⟩ }))

def OreId.road (o : OreId) : Way :=
  match o.side with
  | .mine => roadsToOres[o.number.val]
  | .theirs => roadsToOres[oresPerSide + o.number.val]
end Game
