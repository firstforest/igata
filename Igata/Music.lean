import Igata.Sound
import Igata.Readable
namespace Igata

abbrev Instrument := (hz seconds : Float) → Sound

structure Stroke where
  start : Nat
  long : Nat
  key : Nat

namespace Stroke
private inductive Mark | note (key : Nat) | hold | rest

private def Mark.scale : Char → Option Nat
  | 'c' => some 0 | 'd' => some 2 | 'e' => some 4 | 'f' => some 5 | 'g' => some 7 | 'a' => some 9 | 'b' => some 11 | _ => none

private def Mark.octave (c : Char) : Option Nat :=
  if '0'.toNat ≤ c.toNat ∧ c.toNat ≤ '8'.toNat then some (12 * (c.toNat - '0'.toNat + 1)) else none

private def Mark.of? : List Char → Option Mark
  | ['.'] => some .rest
  | ['-'] => some .hold
  | [name, octave] => do return .note ((← octaveOf octave) + (← scale name))
  | [name, '#', octave] => do return .note ((← octaveOf octave) + (← scale name) + 1)
  | [name, 'b', octave] => do return .note ((← octaveOf octave) + (← scale name) - 1)
  | _ => none
where octaveOf := Mark.octave

private structure Word where
  column : Nat
  letters : List Char

private def words (column : Nat) (open? : Option Word) : List Char → List Word
  | [] => open?.toList
  | ' ' :: rest => open?.toList ++ words (column + 1) none rest
  | c :: rest => words (column + 1) (some (match open? with | none => ⟨column, [c]⟩ | some w => { w with letters := w.letters ++ [c] })) rest

private structure Written where
  strokes : List Stroke := []
  sounding : Bool := false

private def Written.next (w : Written) (row place : Nat) (word : Word) : Reading Written :=
  match Mark.of? word.letters with
  | none => .error (.mark row word.column s!"`{String.ofList word.letters}` という音は無い")
  | some .rest => .ok { w with sounding := false }
  | some (.note key) => .ok { strokes := { start := place, long := 1, key } :: w.strokes, sounding := true }
  | some .hold => match w.sounding, w.strokes with
    | true, last :: before => .ok { w with strokes := { last with long := last.long + 1 } :: before }
    | _, _ => .error (.mark row word.column "伸ばす音が無い")

private def ofLine (row : Nat) : (place : Nat) → List Word → Written → Reading Written
  | _, [], w => .ok w
  | place, word :: rest, w => (w.next row place word).bind (ofLine row (place + 1) rest)

private def ofLines (steps : Nat) : (row : Nat) → List String → Written → Reading Written
  | _, [], w => .ok w
  | row, line :: rest, w =>
    let words := words 0 none line.toList
    if words.length = steps then (ofLine row (row * steps) words w).bind (ofLines steps (row + 1) rest)
    else .error (.line row s!"1小節は{steps}個で書く。いまは{words.length}個")

def read (steps bars : Nat) (score : List String) : Reading (List Stroke) :=
  if score.length = bars then (ofLines steps 0 score {}).map (·.strokes)
  else .error (.whole s!"{bars}小節で書く。いまは{score.length}小節")
end Stroke

structure Part (steps bars : Nat) where
  private mk ::
  private sound : (secondsPerStep : Float) → Sound

namespace Part
variable {steps bars : Nat}

def silent : Part steps bars := ⟨fun _ => []⟩

def tune (instrument : Instrument) (score : List String) (readable : (Stroke.read steps bars score).sound := by read_map) : Part steps bars :=
  ⟨fun step => ((Stroke.read steps bars score).get readable).flatMap fun s =>
    (instrument (Sound.note s.key.fastFloat) (s.long.fastFloat * step)).later (s.start.fastFloat * step)⟩

def readBeats (steps bars : Nat) (kit : Char → Option Sound) (score : List String) : Reading (Vector Sound (bars * steps)) := do
  (← Chart.read steps bars score).cells fun | '.' => some [] | c => kit c

def beats (kit : Char → Option Sound) (score : List String) (readable : (readBeats steps bars kit score).sound := by read_map) : Part steps bars :=
  ⟨fun step => ((readBeats steps bars kit score).get readable).toList.zipIdx.flatMap fun (hit, i) => hit.later (i.fastFloat * step)⟩

def loop {whole : Nat} (every : Nat) (part : Part steps every) (_fits : every ∣ whole := by decide) : Part steps whole :=
  ⟨fun step => (List.range (whole / every)).flatMap fun i => (part.sound step).later ((i * (steps * every)).fastFloat * step)⟩

def soundAt (part : Part steps bars) (secondsPerStep : Float) : Sound := part.sound secondsPerStep
end Part

structure Song (Layer : Type) where
  private mk ::
  private score : FloatArray

structure Playing where
  private mk ::
  private score : FloatArray
  private levels : List Float

namespace Song
variable {Layer : Type} [Listed Layer]

def write (beatsPerMinute : Pos) (steps bars : Nat) (part : Layer → Part steps bars) (_lasts : 0 < steps * bars := by decide) : Song Layer :=
  let secondsPerStep := 15 / beatsPerMinute.val.fastFloat
  let layers : Array Layer := Listed.all
  let start := FloatArray.empty.push secondsPerStep |>.push (steps * bars).fastFloat |>.push layers.size.fastFloat
  ⟨layers.foldl (init := start) fun b layer =>
    let voices := Sound.encode [(part layer).soundAt secondsPerStep]
    voices.foldl (init := b.push voices.size.fastFloat) .push⟩

def play (song : Song Layer) (level : Layer → Float) : Playing :=
  ⟨song.score, (Listed.all : Array Layer).toList.map fun layer => max 0 (min 1 (level layer))⟩
end Song

def Playing.encode (all : List Playing) : FloatArray :=
  all.foldl (init := .empty) fun b p =>
    p.levels.foldl (init := p.score.foldl (init := b.push p.score.size.fastFloat) .push) .push
end Igata
