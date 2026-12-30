import Igata.Draw
namespace Igata

structure Ui.Spot (Act : Type) where
  private mk ::
  act : (fromCenter : Vec2) → Act
  keys : UInt32
  center : Vec2
  size : Vec2

structure Ui.Placed (Act : Type) where
  private mk ::
  look : Draw Unit
  spots : Array (Ui.Spot Act)
  solid : Array (Vec2 × Vec2) := #[]

structure Ui.Part (Act : Type) where
  private mk ::
  size : Vec2
  place : (center : Vec2) → Ui.Placed Act

abbrev Ui (Act : Type) := StateM (Array (Ui.Part Act))

inductive Ui.Anchor | topLeft | top | topRight | left | center | right | bottomLeft | bottom | bottomRight

abbrev Ui.Pinned (Act : Type) := StateM (Array (Ui.Placed Act))

inductive Ui.Answer (View Act : Type) where
  | look (next : View)
  | act (act : Act)

namespace Ui
variable {Act Act' : Type}

private def Placed.join (parts : Array (Placed Act)) : Placed Act :=
  { look := parts.forM (·.look), spots := parts.flatMap (·.spots), solid := parts.flatMap (·.solid) }

private def add (p : Part Act) : Ui Act Unit := modify (·.push p)

private inductive Axis | across | down

private def Axis.along : Axis → Vec2 → Float | .across => (·.x) | .down => (·.y)
private def Axis.cross : Axis → Vec2 → Float | .across => (·.y) | .down => (·.x)
private def Axis.vec : Axis → (along cross : Float) → Vec2 | .across => fun a c => ⟨a, c⟩ | .down => fun a c => ⟨c, a⟩

private def line (axis : Axis) (gap : Float) (inner : Ui Act Unit) : Part Act :=
  let parts := (inner #[]).2
  let length := parts.foldl (· + axis.along ·.size) (gap * (parts.size - 1).fastFloat)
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

def row (gap : Float := 0) (inner : Ui Act Unit) : Ui Act Unit := add (line .across gap inner)
def column (gap : Float := 0) (inner : Ui Act Unit) : Ui Act Unit := add (line .down gap inner)

private def fontIndependentWidth (s : String) (size : Float) : Float :=
  s.foldl (fun w ch => w + if ch.val < 0x2000 then size * 0.6 else size) 0

def text (s : String) (size : Float) (color : Color) : Ui Act Unit :=
  add { size := ⟨fontIndependentWidth s size, size⟩, place center := { look := Draw.text s center size color, spots := #[] } }

def picture (size : Vec2) (look : (center : Vec2) → Draw Unit) : Ui Act Unit :=
  add { size, place center := { look := look center, spots := #[] } }

def frame (size : Vec2) (fill edge : Color) (round : Float := 0) (inner : Ui Act Unit) : Ui Act Unit :=
  add { size, place center :=
    let back : Draw Unit := Draw.freehand do
      Draw.box center size fill round
      Draw.box center size edge round (outline := 2)
    .join #[{ look := back, spots := #[], solid := #[(center, size)] }, (line .down 0 inner).place center] }

private def touchable (spot : Vec2 → Vec2 → Spot Act) (face : Ui Empty Unit) : Ui Act Unit :=
  let face := line .down 0 face
  add { size := face.size, place center := { look := (face.place center).look, spots := #[spot center face.size], solid := #[(center, face.size)] } }

def pad (act : (fromCenter : Vec2) → Act) (face : Ui Empty Unit) : Ui Act Unit :=
  touchable (fun center size => { act, keys := 0, center, size }) face

private def acceptIf (focused : Bool) : UInt32 := if focused then UiKey.accept.bits else 0

def button (act : Act) (face : Ui Empty Unit) (focused : Bool := false) : Ui Act Unit :=
  touchable (fun center size => { act := fun _ => act, keys := acceptIf focused, center, size }) face

def shortcut {press : Type} [Shortcuts press] (act : Act) (key : press) (face : Ui Empty Unit) (focused : Bool := false) : Ui Act Unit :=
  touchable (fun center size => { act := fun _ => act, keys := Shortcuts.bits key ||| acceptIf focused, center, size }) face

def anywhere (act : Act) (face : Ui Empty Unit) : Ui Act Unit :=
  touchable (fun center size => { act := fun _ => act, keys := UiKey.accept.bits ||| Input.touch, center, size }) face

def onMove (act : Dir → Act) (inner : Ui Act Unit) : Ui Act Unit :=
  let inner := line .down 0 inner
  add { size := inner.size, place center :=
    let { look, spots, solid } := inner.place center
    { look, solid, spots := (Listed.all : Array Dir).map (fun dir => { act := fun _ => act dir, keys := (UiKey.move dir).bits, center, size := .zero }) ++ spots } }

private def before {n : Nat} (i : Fin n) : Fin n := ⟨i.val - 1, by omega⟩
private def after {n : Nat} (i : Fin n) : Fin n := i.next?.getD i

private def beside {n : Nat} (perLine : Nat) (i : Fin n) : Dir → Fin n
  | .left => before i
  | .right => after i
  | .up => if n ≤ perLine then before i else if i.val < perLine then i else ⟨i.val - perLine, by omega⟩
  | .down => if n ≤ perLine then after i else if h : i.val + perLine < n then ⟨i.val + perLine, h⟩ else i

def choices {n : Nat} (perLine : Nat) (gap : Float) (focus : Fin n) (face : Fin n → (focused : Bool) → Ui Empty Unit) : Ui (Answer (Fin n) (Fin n)) Unit :=
  onMove (fun dir => .look (beside perLine focus dir)) do
    column gap do
      for line in List.range ((n + perLine - 1) / perLine) do
        row gap do
          for i in (List.finRange n).filter (·.val / perLine = line) do
            button (.act i) (face i (i == focus)) (focused := i == focus)

def map (f : Act → Act') (inner : Ui Act Unit) : Ui Act' Unit :=
  let inner := line .down 0 inner
  add { size := inner.size, place center :=
    let { look, spots, solid } := inner.place center
    { look, solid, spots := spots.map fun { act, keys, center, size } => { act := f ∘ act, keys, center, size } } }

def posed (pose : Pose) (inner : Ui Act Unit) : Ui Act' Unit :=
  let inner := line .down 0 inner
  add { size := inner.size, place center :=
    let { look, solid, .. } := inner.place center
    { look := Draw.posed pose center look, spots := #[], solid := if pose.hidden then #[] else solid.map fun (c, size) => (pose.apply center c, size * pose.scale) } }

private def Anchor.pull : Anchor → Vec2
  | .topLeft => ⟨-1, -1⟩ | .top => ⟨0, -1⟩ | .topRight => ⟨1, -1⟩
  | .left => ⟨-1, 0⟩ | .center => ⟨0, 0⟩ | .right => ⟨1, 0⟩
  | .bottomLeft => ⟨-1, 1⟩ | .bottom => ⟨0, 1⟩ | .bottomRight => ⟨1, 1⟩

def pinned (anchor : Anchor) (margin : Float) (inner : Ui Act Unit) : Pinned Act Unit :=
  let inner := line .down 0 inner
  let room (screen own : Float) : Float := (screen - own) / 2 - margin
  modify (·.push (inner.place (Draw.center + ⟨anchor.pull.x * room Draw.screenW inner.size.x, anchor.pull.y * room Draw.screenH inner.size.y⟩)))

private def placed (ui : Ui Act Unit) : Placed Act := (line .down 0 ui).place Draw.center

private def Spot.pressable (s : Spot Act) : Bool := s.size.x > 0 && s.keys &&& Input.touch == 0

private def Placed.draw (placed : Placed Act) : Draw Unit := do
  let { look, spots, .. } := placed
  Draw.through .screen look
  for s in spots do if s.pressable then Draw.pressArea s.center s.size

private def covers (center size p : Vec2) : Bool :=
  (p.x - center.x).abs < size.x / 2 && (p.y - center.y).abs < size.y / 2

private def Placed.pressed (placed : Placed Act) (i : Input) : Option (Spot Act) :=
  placed.spots.find? (i.starts ·.keys) <|>
    if i.starts Input.touch then placed.spots.find? fun s => covers s.center s.size i.pointer.vec else none

private def Spot.actAt (s : Spot Act) (i : Input) : Act := s.act (i.pointer.vec - s.center)

structure Received (Act action : Type) where
  act : Option Act
  rest : action

private def Placed.receive {action : Type} [Actions action] (placed : Placed Act) (i : Input) : Received Act action :=
  let spot := placed.pressed i
  let onPart := { i with covered := placed.solid.any fun (center, size) => covers center size i.pointer.vec }
  { act := spot.map (·.actAt i), rest := (match spot with | some s => onPart.without s.keys | none => onPart).withoutScreen }

def draw (ui : Ui Act Unit) : Draw Unit := ui.placed.draw
def pressed (ui : Ui Act Unit) (i : Input) : Option Act := (ui.placed.pressed i).map (·.actAt i)
def receive {action : Type} [Actions action] (ui : Ui Act Unit) (i : Input) : Received Act action := ui.placed.receive i

namespace Pinned
private def placed (ui : Pinned Act Unit) : Placed Act := .join (ui #[]).2
def draw (ui : Pinned Act Unit) : Draw Unit := ui.placed.draw
def pressed (ui : Pinned Act Unit) (i : Input) : Option Act := (ui.placed.pressed i).map (·.actAt i)
def receive {action : Type} [Actions action] (ui : Pinned Act Unit) (i : Input) : Received Act action := ui.placed.receive i
end Pinned
end Ui
end Igata
