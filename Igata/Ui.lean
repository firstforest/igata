import Igata.Draw
namespace Igata

/-- 押せる場所 -/
structure Ui.Spot (Act : Type) where
  private mk ::
  act : Act
  keys : List Button
  center : Vec2
  size : Vec2

/-- 置いた後の画面。見た目と押せる場所は、必ず同じ所にできる -/
structure Ui.Placed (Act : Type) where
  private mk ::
  look : Draw Unit
  spots : Array (Ui.Spot Act)

/-- 置く前の部品 -/
structure Ui.Part (Act : Type) where
  private mk ::
  size : Vec2
  place : (center : Vec2) → Ui.Placed Act

/-- 画面。`Act` は、この画面で起こせる操作 -/
abbrev Ui (Act : Type) := StateM (Array (Ui.Part Act))

namespace Ui
variable {Act : Type}

private def Placed.join (parts : Array (Placed Act)) : Placed Act :=
  { look := parts.forM (·.look), spots := parts.flatMap (·.spots) }

private def add (p : Part Act) : Ui Act Unit := modify (·.push p)

private inductive Axis | across | down

private def Axis.along : Axis → Vec2 → Float | .across => (·.x) | .down => (·.y)
private def Axis.cross : Axis → Vec2 → Float | .across => (·.y) | .down => (·.x)
private def Axis.vec : Axis → (along cross : Float) → Vec2 | .across => fun a c => ⟨a, c⟩ | .down => fun a c => ⟨c, a⟩

private def line (axis : Axis) (gap : Float) (inner : Ui Act Unit) : Part Act :=
  let parts := (inner #[]).2
  let length := parts.foldl (· + axis.along ·.size) (gap * (parts.size - 1).float)
  let width := parts.foldl (fun w p => max w (axis.cross p.size)) 0
  { size := axis.vec length width
    place center := .join <| Id.run do
      let mut placed := #[]
      let mut from_ := -length / 2
      for p in parts do
        let long := axis.along p.size
        placed := placed.push (p.place (center + axis.vec (from_ + long / 2) 0))
        from_ := from_ + long + gap
      return placed }

/-- 横に並べる -/
def row (gap : Float := 0) (inner : Ui Act Unit) : Ui Act Unit := add (line .across gap inner)
/-- 縦に並べる -/
def column (gap : Float := 0) (inner : Ui Act Unit) : Ui Act Unit := add (line .down gap inner)

-- 本当の幅はブラウザの字体で変わる。同じ操作で同じ結果にするため、字数だけで決める
private def widthOf (s : String) (size : Float) : Float :=
  s.foldl (fun w ch => w + if ch.val < 0x2000 then size * 0.6 else size) 0

def text (s : String) (size : Float) (color : Color) : Ui Act Unit :=
  add { size := ⟨widthOf s size, size⟩, place center := { look := Draw.text s center size color, spots := #[] } }

/-- 枠。中身は真ん中に縦に並ぶ -/
def frame (size : Vec2) (fill edge : Color) (round : Float := 0) (inner : Ui Act Unit) : Ui Act Unit :=
  add { size, place center :=
    let back : Draw Unit := do
      Draw.box center size fill round
      Draw.box center size edge round (outline := 2)
    .join #[{ look := back, spots := #[] }, (line .down 0 inner).place center] }

/-- 中身を、`keys` か、その場所のクリックで押せるようにする。`Empty` なので、中にもう1つは置けない -/
def button (act : Act) (keys : List Button) (face : Ui Empty Unit) : Ui Act Unit :=
  let face := line .down 0 face
  add { size := face.size, place center :=
    { look := (face.place center).look, spots := #[{ act, keys, center, size := face.size }] } }

private def placed (ui : Ui Act Unit) : Placed Act := (line .down 0 ui).place Draw.center

/-- 画面の真ん中に描く -/
def draw (ui : Ui Act Unit) : Draw Unit := do Draw.screen; ui.placed.look

private def Spot.covers (s : Spot Act) (p : Vec2) : Bool :=
  (p.x - s.center.x).abs ≤ s.size.x / 2 && (p.y - s.center.y).abs ≤ s.size.y / 2

/-- いま押された操作 -/
def pressed (ui : Ui Act Unit) (i : Input) : Option Act :=
  let spots := ui.placed.spots
  let spot := spots.find? (·.keys.any i.pressed) <|>
    if i.pressed .fire then spots.find? (·.covers i.pointer) else none
  spot.map (·.act)
end Ui
end Igata
