import fs from 'node:fs';
import path from 'node:path';
import { root, buildEngine, Compiler } from './build.mjs';
import { Runtime, Session } from '../host/core.js';

const range = n => Array.from({ length: n }, (_, k) => k + 1);
const file = (imports, body) => `${imports.map(i => `import ${i}`).join('\n')}\nnamespace Game\nopen Igata\n\n${body}\nend Game\n`;

const ward = k => file(['Game.Base'], `/-- 区画 -/
structure Ward${k} where
  /-- 数 -/
  count : Nat := 0
  /-- 命 -/
  life : Life := ⟨3, by decide⟩
deriving Repr

def Ward${k}.grow (w : Ward${k}) (n : Nat) : Ward${k} := { w with count := twice (w.count + n) }

def Ward${k}.score [Scored Nat] (w : Ward${k}) : Nat := Scored.score w.count + w.life.val

theorem Ward${k}.calm : twice 0 = 0 := by simp
`);

const fixture = wards => ({
  Tuning: file(['Igata'], `/-- 調整値 -/
tuning Tuning where
  /-- 速さ -/
  speed : 0 .. 9 := 2
  /-- 広さ -/
  width : 0 .. 9 := 3
`),
  Actions: file(['Igata'], `/-- 操作 -/
actions Action where
  /-- 歩く -/
  walk : Move := arrows, wasd
  /-- もどす -/
  undo : Press := keyZ, backspace
`),
  Base: file(['Game.Tuning', 'Game.Actions'], `def limit : Nat := 8

abbrev Life := { n : Nat // n < limit }

def step1 : Nat := 1

def spare : Nat := 4

def unused : Nat := 5

@[noinline] def twice (n : Nat) : Nat := n * 2

@[simp] theorem twice_zero : twice 0 = 0 := rfl

class Scored (α : Type) where
  score : α → Nat

instance plain : Scored Nat := ⟨fun n => n⟩

macro "seven" : term => \`(7)
`),
  ...Object.fromEntries(range(wards).map(k => [`Ward${k}`, ward(k)])),
  Use: file(['Game.Base'], `/-- 灯り -/
machine Lamp where
  /-- 消 -/
  state Dark
  /-- 点 -/
  state Lit where
    /-- 油 -/
    oil : Nat
  /-- 置く -/
  entry place : Dark := {}
  /-- 点ける -/
  transition light (_d : Dark) : Lit := { oil := 9 }

def useSeven : Nat := seven

section
variable (extra : Nat)

def useExtra : Nat := extra + spare
end

def table : Array Nat := #[twice spare, seven, step1]

def total : Nat := table.foldl (· + ·) 0
`),
  World: file([...range(wards).map(k => `Game.Ward${k}`), 'Game.Use'], `inductive Cue | tick

/-- 世界 -/
structure World where
${range(wards).map(k => `  /-- 区画${k} -/
  ward${k} : Ward${k} := {}`).join('\n')}
deriving Repr
`),
  Step: file(['Game.World'], `@[export game_init] def init (_ : UInt32) : World := {}

@[export game_step] def step [Tuning] (w : World) (_ : Input) : World × Array Cue := ({ w with ward1 := w.ward1.grow step1 }, #[.tick])
`),
  Look: file(['Game.World'], `@[export game_draw] def look [Tuning] (w : World) : FloatArray := #[w.ward1.score.toFloat, Tuning.speed.val].foldl .push .empty

@[export game_hear] def heard (cues : Array Cue) : FloatArray := cues.foldl (fun a _ => a.push 1) .empty

@[export game_dump] def dump (w : World) : String := toString (repr w) ++ toString (w.ward1.count + total)
`),
});

const swap = (name, from, to) => files => { if (!files[name].includes(from)) throw new Error(`${name} に「${from}」が無い`); return { ...files, [name]: files[name].replace(from, () => to) }; };
const both = (...fs) => files => fs.reduce((x, f) => f(x), files);
const computing = what => both(swap('Use', 'def total', `def lone : Nat := ${what}\n\ndef total`), swap('Look', '+ total', '+ total + lone'));
const chasing = (one, many) => `/-- 務め -/
machine Duty (foes : Array Nat) where
  /-- 休む -/
  state Rest
  /-- また追う -/
  state Again where
    /-- 相手 -/
    target : Ref foes, lost => Rest
  /-- 追う -/
  state Chase where
    /-- 相手 -/
    target : Ref foes${one}
    /-- 当たった相手 -/
    struck : Array (Ref foes)${many}
  /-- 始め -/
  entry rest : Rest := {}
  /-- 狙う -/
  entry hunt (target : Ref foes) : Chase := { target, struck := #[] }`;
const received = (screen, holds) => `#guard
  let keys := Input.fourWay 0 .left ||| Input.fourWay Input.firstOfActions .left ||| Input.signal (Input.firstOfActions + 4)
  let heard : Ui.Received Dir Action := (${screen}).receive { held := keys, fresh := keys, pointer := ⟨0, 0⟩ }
  ${holds}`;
const drawing = map => `def Walls.read (map : List String) : Reading (Vector Bool 6) := do
  (← Chart.read 3 2 map).cells fun | '#' => some true | '.' => some false | _ => none

def Walls.draw (map : List String) (readable : (Walls.read map).sound := by read_map) : Vector Bool 6 := (Walls.read map).get readable

def walls : Vector Bool 6 := Walls.draw [${map.map(l => `"${l}"`).join(', ')}]`;
const humming = bar => swap('Look', '@[export game_hear]', `def hum : Song Unit := .write 120 (steps := 4) (bars := 1) fun _ => .tune (fun hz seconds => Sound.tone .sine hz seconds) ["${bar}"]

def music [Tuning] (_ : World) : List Playing := [hum.play fun _ => 1]

plays music

@[export game_hear]`);
const anyState = halt => `/-- 扉 -/
machine Door where
  /-- 閉 -/
  state Closed
  /-- 開 -/
  state Open
  /-- 止める -/
  ${halt} : Closed := {}`;
const torch = (goal, body = '{ wick := l.wick }') => `/-- 灯り -/
machine Torch where
  /-- 点いている -/
  state On where
    /-- 油 -/
    oil : Nat
    /-- 明るさ -/
    glow : Nat
    /-- 芯 -/
    wick : Nat
  /-- 消えている -/
  state Off where
    /-- 明るさ -/
    glow : Nat := 0
    /-- 芯 -/
    wick : Nat
  /-- 点く -/
  entry light : On := { oil := 9, glow := 5, wick := 3 }
  /-- 消す -/
  transition snuff (l : On) : ${goal} := ${body}`;
const ajar = (name, goals) => `/-- 扉 -/
machine Door where
  /-- 閉 -/
  state Closed
  /-- 開 -/
  state Open
  ${name}
  transition swing (d : Open) (wind : Bool) : ${goals} := if wind then .closed {} else .open d`;
const beforeTotal = code => swap('Use', 'def total', `${code}\n\ndef total`);
const saving = both(beforeTotal('/-- 札 -/\nstructure Plain where\n  /-- 1 -/\n  one : Nat := 1\nderiving Repr, Savable'), swap('World', 'where\n', 'where\n  /-- 札 -/\n  kept : Records Plain := .blank\n'), swap('World', 'end Game', 'saves World.kept\nend Game'), swap('Look', '+ total)', '+ total) ++ saved w'));
const each = f => files => Object.keys(files).filter(n => /^Ward/.test(n)).reduce((x, n) => f(n)(x), files);

const staged = both(swap('Use', 'def table', `structure Scene where
  seen : Nat
  other : Nat

instance : Gathers Nat Nat := ⟨0, Nat.add, Nat.add_right_comm⟩

/-- 合計 -/
stage sum (scene : Scene) : Nat

/-- 1つ目 -/
system first in sum reads seen := emit (twice seen)

/-- 2つ目 -/
system second in sum reads other := emit other

assemble sum

structure Total where
  sum : Nat

/-- 倍にする -/
stage double (sum : Nat) : Total := ⟨twice sum⟩

/-- 数える -/
flow count : Scene → Total := sum → double

def table`), computing('(count ⟨5, 6⟩).sum'));
const third = '/-- 3つ目 -/\nsystem third in sum reads seen := emit seen\n\n';

const apart = files => {
  const at = files.Use.indexOf('structure Scene'), end = files.Use.indexOf('/-- 1つ目'), plan = files.Use.slice(at, end);
  return both(swap('World', 'import Game.Use', 'import Game.Use\nimport Game.Far'), swap('Use', 'import Game.Base', 'import Game.Plan'), swap('Use', plan, ''))({ ...files, Plan: file(['Game.Base'], plan), Far: file(['Game.Plan'], '/-- 遠く -/\nsystem far in sum reads seen := emit seen') });
};

const dyed = both(files => ({ ...files, Palette: file(['Igata'], `/-- 色 -/
palette where
  /-- 地 -/
  ground
  /-- 線 -/
  line

/-- 配色 -/
themes Theme where
  /-- 昼 -/
  day where
    ground := 0xffffff
    line := 0x101010
  /-- 夜 -/
  night where
    ground := 0x101010
    line := 0xffffff
`) }), swap('Look', 'import Game.World', 'import Game.World\nimport Game.Palette'), swap('Look', '@[export game_draw]', 'def paint : Draw Unit := do Draw.clear ground; Draw.freehand do Draw.circle ⟨0, 0⟩ 5 line\n\n@[export game_draw]'),
  swap('Look', '#[w.ward1.score.toFloat, Tuning.speed.val].foldl .push .empty', '(Draw.renderIn Theme.day paint).push w.ward1.score.toFloat'));

const hung = both(dyed, files => ({ ...files, Pictures: file(['Igata', 'Game.Palette'], `structure Face where
  size : Float := 5

/-- 絵 -/
pictures where
  /-- 猫 -/
  cat (f : Face) := fun p => Draw.circle p f.size line
  /-- 犬 -/
  dog (f : Face) := fun p => Draw.circle p 7 line
`) }), swap('Look', 'import Game.Palette', 'import Game.Palette\nimport Game.Pictures'),
  swap('Look', 'Draw.freehand do Draw.circle ⟨0, 0⟩ 5 line', 'cat.draw { pos := ⟨9, 9⟩, scale := 8 } {}; dog.draw { pos := ⟨5, 5⟩ } {}'));

const changes = [
  { name: '役割の色', before: dyed, change: swap('Palette', '0xffffff', '0xeeeeee'), checked: 1 },
  { name: '役割とその色を足す', before: dyed, change: both(swap('Palette', '  line\n', '  line\n  /-- 印 -/\n  spot\n'), swap('Palette', 'line := 0x101010', 'line := 0x101010\n    spot := 1'), swap('Palette', 'line := 0xffffff', 'line := 0xffffff\n    spot := 2'), swap('Look', '5 line', '5 spot')), moves: true },
  { name: 'テーマを足す', before: dyed, change: both(swap('Palette', '  /-- 夜 -/', '  /-- 夕 -/\n  dusk where\n    ground := 1\n    line := 2\n  /-- 夜 -/'), swap('Look', 'Theme.day', 'Theme.night')), moves: true },
  { name: '役割だけを足す', before: dyed, change: swap('Palette', '  line\n', '  line\n  /-- 印 -/\n  spot\n'), wrong: ['Palette', 'spot の色が無い'] },
  { name: '色の足りないテーマ', before: dyed, change: swap('Palette', '    line := 0x101010\n', ''), wrong: ['Palette', 'line の色が無い'] },
  { name: '無い役割を塗る', before: dyed, change: swap('Palette', 'line := 0x101010', 'lines := 0x101010'), wrong: ['Palette', '`lines` という色の役割は無い'] },
  { name: 'パレットに無い色で描く', before: dyed, change: swap('Look', '5 line', '5 0xff0000'), wrong: ['Look', 'OfNat Color'] },
  { name: 'パレットの色を混ぜる', before: dyed, change: swap('Look', '5 line', '5 (line.mix ground 0.5)'), wrong: ['Look', 'mix'] },
  { name: '役割の番号から色を作る', before: dyed, change: swap('Look', '5 line', '5 (Color.ofRole 1)'), wrong: ['Look', '色をじかに'] },
  { name: 'モデルに色の役割を持つ', before: dyed, change: both(swap('World', 'import Game.Use', 'import Game.Use\nimport Game.Palette'), swap('World', 'inductive Cue', 'def lone : Color := line\n\ninductive Cue')) },
  { name: 'パレットの色を透かす', before: dyed, change: swap('Look', '5 line', '5 (line.fade 0.5)'), moves: true },
  { name: '絵を足す', before: hung, change: both(swap('Pictures', '  /-- 犬 -/', '  /-- 鳥 -/\n  bird (f : Face) := fun p => Draw.box p ⟨3, 4⟩ line\n  /-- 犬 -/'), swap('Look', 'cat.draw', 'bird.draw')), moves: true },
  { name: '絵の置き方', before: hung, change: swap('Look', 'scale := 8', 'scale := 8, facing := .left'), checked: 1, moves: true },
  { name: '図形の無い絵', before: hung, change: swap('Pictures', 'cat (f : Face) := fun p => Draw.circle p f.size line', 'cat'), wrong: ['Pictures', '('] },
  { name: '絵に無い名前で描く', before: hung, change: swap('Look', 'cat.draw', 'cow.draw'), wrong: ['Look', 'cow'] },
  { name: '絵に並べない図形', before: dyed, change: swap('Look', 'Draw.freehand do Draw.circle', 'Draw.circle'), wrong: ['Look', 'Sketch'] },
  { name: '同じ名前の絵', before: hung, change: swap('Pictures', '  dog (f', '  cat (f'), wrong: ['Pictures', 'もう書いてある'] },
  { name: '表示名の無い絵', before: hung, change: swap('Pictures', '  /-- 猫 -/\n', ''), wrong: ['Pictures', '表示名'] },
  { name: '普段の様子が決まらない絵', before: hung, change: swap('Pictures', 'size : Float := 5', 'size : Float'), wrong: ['Pictures', 'size'] },
  { name: '番号で絵を選ぶ', before: hung, change: swap('Look', 'cat.draw', '(Picture.drawnBy 0 fun (_ : Face) p => Draw.circle p 5 line).draw'), wrong: ['Look', '画像を番号で'] },
  { name: '段の規則の中身', before: staged, change: swap('Use', 'emit other', 'emit (other + 1)'), checked: 1, moves: true },
  { name: '段の規則を足す', before: staged, change: swap('Use', 'assemble sum', `${third}assemble sum`), moves: true },
  { name: '段の規則を消す', before: staged, change: swap('Use', '/-- 2つ目 -/\nsystem second in sum reads other := emit other\n\n', ''), moves: true },
  { name: '前の規則を直して、規則を足す', before: staged, change: both(swap('Use', 'emit (twice seen)', 'emit (twice seen + 1)'), swap('Use', 'assemble sum', `${third}assemble sum`)), moves: true },
  { name: '前の規則を消して、規則を足す', before: staged, change: both(swap('Use', '/-- 1つ目 -/\nsystem first in sum reads seen := emit (twice seen)\n\n', ''), swap('Use', 'assemble sum', `${third}assemble sum`)), moves: true },
  { name: '組み立て忘れた段', before: staged, change: swap('Use', 'def table', '/-- 別の合計 -/\nstage other (scene : Scene) : Nat\n\ndef table'), wrong: ['Use', 'other'] },
  { name: '段を流れから外す', before: staged, change: both(swap('Use', 'sum → double', 'sum'), swap('Use', 'count : Scene → Total', 'count : Scene → Nat'), swap('Use', '(count ⟨5, 6⟩).sum', 'count ⟨5, 6⟩')), wrong: ['Use', 'double'] },
  { name: '流れに並べたまま、段をやめる', before: staged, change: swap('Use', '/-- 倍にする -/\nstage double', 'def double'), wrong: ['Use', 'stage'] },
  { name: '流れをやめて、段をじかに呼ぶ', before: staged, change: swap('Use', '/-- 数える -/\nflow count : Scene → Total := sum → double', 'def count (s : Scene) : Total := double (sum s)'), wrong: ['Use', '段'] },
  { name: '当てはまる物が2つある段', before: staged, change: swap('Use', 'def table', `structure Slot (n : Nat) where
  held : Nat

/-- 1つ目を作る -/
stage one (seed : Nat) : Slot 1 := ⟨seed⟩

/-- 2つ目を作る -/
stage two (seed : Nat) : Slot 2 := ⟨seed⟩

/-- 開ける -/
stage unwrap (slot : Slot n) : String := toString slot.held

/-- 開けて終わる -/
flow opened : Nat → String := one → two → unwrap

def table`), wrong: ['Use', '2つ'] },
  { name: '組を出す段', before: both(swap('Use', 'def table', `/-- 分ける -/
stage divide (n : Nat) : String × Bool × Array Nat := (toString n, n == 3, #[n])

/-- 見る -/
stage peek (b : Bool) (xs : Array Nat) : Option Nat := if b then xs[0]? else none

/-- 分けて見る -/
flow divided : Nat → Option Nat × String := divide → peek

def table`), computing('(divided 3).1.getD 0')), change: swap('Use', 'n == 3, #[n]', 'n == 3, #[n + 1]'), moves: true },
  { name: '組み立てに届かない規則', before: staged, change: files => apart(files), wrong: ['Far', '規則'] },
  { name: '段をやめて、じかに呼ぶ', before: staged, change: both(swap('Use', '/-- 倍にする -/\nstage double', 'def double'), swap('Use', 'sum → double', 'sum'), swap('Use', 'count : Scene → Total', 'count : Scene → Nat'), swap('Use', '(count ⟨5, 6⟩).sum', '(double (count ⟨5, 6⟩)).sum')) },
  { name: '書き手ごとに名前の違う型', before: staged, change: both(swap('Use', 'def table', `structure Kept (n : Nat) where
  items : Array (Fin (n + 1))

/-- 選ぶ -/
stage choose (size : Nat) : Array (Fin (size + 1)) := #[0]

/-- しまう -/
stage keep (items : Array (Fin (n + 1))) : Kept n := ⟨items⟩

/-- 数え直す -/
stage recount (kept : Kept n) : String := toString kept.items.size

/-- 選んで数える -/
flow picked : Nat → String := choose → keep → recount

/-- 数えるだけ -/
flow counted : Kept n → String := recount

def table`)) },
  { name: '組み立てた後の規則', before: staged, change: swap('Use', 'def table', `${third}def table`), wrong: ['Use', 'assemble'] },
  { name: '段の型', before: staged, change: swap('Use', 'stage sum (scene : Scene) : Nat', 'stage sum (scene : Scene) : String'), wrong: ['Use', 'Gathers'] },
  { name: '段の中身', before: staged, change: swap('Use', '⟨twice sum⟩', '⟨twice sum + 1⟩'), checked: 2, moves: true },
  { name: '段の順', before: staged, change: swap('Use', 'sum → double', 'double → sum'), wrong: ['Use', '受け取る'] },
  { name: '並べ忘れた段', before: staged, change: swap('Use', 'def table', '/-- 半分 -/\nstage half (sum : Nat) : Total := ⟨sum / 2⟩\n\ndef table'), wrong: ['Use', 'half'] },
  { name: '段をじかに呼ぶ', before: staged, change: swap('Use', '(count ⟨5, 6⟩)', '(double 3)'), wrong: ['Use', 'じか'] },
  { name: '宣言していない物を読む規則', before: staged, change: swap('Use', 'emit other', 'emit (other + seen)'), wrong: ['Use', 'reads'] },
  { name: '関数の中身', change: swap('Ward1', 'w.count + n)', 'w.count + n + 1)'), checked: 1 },
  { name: '共有する関数の中身', change: swap('Base', 'n * 2', 'n + n'), checked: 1 },
  { name: '計算済みの値の元', change: swap('Base', 'n * 2', 'n * 3'), checked: 1, moves: true },
  { name: 'あとの枝で使う関数', before: both(swap('Use', 'def table', '@[noinline] def pick (n : Nat) : Nat := if n > 3 then twice n else 1\n\ndef table'), computing('pick 5')), change: swap('Base', 'n * 2', 'n * 3'), moves: true },
  { name: '構造体に入れた関数', before: both(swap('Use', 'def table', 'structure Rule where\n  apply : Nat → Nat\n  bonus : Nat\n\n@[noinline] def run (r : Rule) : Nat := r.apply 3 + r.bonus\n\ndef rule : Rule := { apply := twice, bonus := 1 }\n\ndef table'), computing('run rule')), change: swap('Base', 'n * 2', 'n * 3'), moves: true },
  { name: '引数で渡す関数', before: both(swap('Use', 'def table', '@[noinline] def run (f : Nat → Nat) : Nat := f 3 + 1\n\ndef table'), computing('run twice')), change: swap('Base', 'n * 2', 'n * 3'), moves: true },
  { name: '引数の多い関数', before: both(swap('Use', 'def table', `@[noinline] def many (${range(18).map(k => `a${k}`).join(' ')} : Nat) (b : Array Nat) : Nat := twice a1 + a18 + b.size\n\n@[noinline] def feed (f : Array Nat → Nat) : Nat := f #[1]\n\ndef table`), computing(`feed (many ${range(18).join(' ')})`)), change: swap('Base', 'n * 2', 'n * 3'), moves: true },
  { name: '起動時に動かす計算', before: both(swap('Use', 'def table', 'def mk : IO Nat := do return twice 7\n\ninitialize kept : Nat ← mk\n\ndef table'), swap('Look', '+ total', '+ total + kept')), change: swap('Base', 'n * 2', 'n * 3'), moves: true },
  { name: '残す物の型', before: saving, change: swap('Use', 'one : Nat := 1', 'one : Nat := 1\n  /-- 2 -/\n  two : Nat := 2'), moves: true },
  { name: '残す物にした状態', before: saving, change: swap('Use', 'def total', 'deriving instance Savable for Lamp.Lit\n\ndef total'), wrong: ['Use', '作り方を限っている'] },
  { name: '残す物にした、世界に無いフィールド', before: saving, change: swap('World', 'saves World.kept', 'saves Plain.one'), wrong: ['World', 'World のフィールド'] },
  { name: '共有する値', change: swap('Base', 'step1 : Nat := 1', 'step1 : Nat := 2'), moves: true },
  { name: '引数', change: both(swap('Ward1', '(n : Nat) : Ward1', '(n m : Nat) : Ward1'), swap('Ward1', 'w.count + n)', 'w.count + n + m)'), swap('Step', 'grow step1', 'grow step1 1')), checked: 2 },
  { name: '宣言を足す', change: both(swap('Base', 'def spare', 'def added : Nat := 6\n\ndef spare'), swap('Step', 'grow step1', 'grow added')), checked: 2 },
  { name: '宣言を消す', change: swap('Base', 'def unused : Nat := 5\n\n', ''), checked: 0 },
  { name: '使っている宣言を消す', change: swap('Base', 'def spare : Nat := 4\n\n', ''), wrong: ['Use', 'spare'] },
  { name: '前提の値', change: swap('Base', 'limit : Nat := 8', 'limit : Nat := 2'), wrong: ['Ward1', ''] },
  { name: '型の間違い', change: swap('Ward1', 'w.count + n)', '"a")'), wrong: ['Ward1', ''] },
  { name: '構文の間違い', change: swap('Ward1', 'w.count + n) }', 'w.count + '), wrong: ['Ward1', ''] },
  { name: 'インスタンス', change: swap('Base', 'fun n => n⟩', 'fun n => n⟩\n\ninstance (priority := high) double : Scored Nat := ⟨fun n => n + n⟩') },
  { name: 'インスタンスの中身', change: swap('Base', 'fun n => n⟩', 'fun n => n + 1⟩') },
  { name: 'reducibleの付け外し', change: swap('Base', 'def spare', '@[reducible] def spare') },
  { name: 'マクロ', change: swap('Base', '`(7)', '`(8)') },
  { name: 'simpの付け外し', change: swap('Base', '@[simp] theorem', 'theorem'), wrong: ['Ward1', 'simp'] },
  { name: '名前の指す先', change: both(swap('Base', 'def spare', 'def Use.spare'), swap('Use', 'open Igata', 'open Igata Use')), },
  { name: 'variable', change: swap('Use', '(extra : Nat)', '(extra : String)'), wrong: ['Use', ''] },
  { name: '操作', change: swap('Actions', 'backspace', 'backspace\n  /-- 戻る -/\n  back : Press := escape') },
  { name: '調整値', change: swap('Tuning', '広さ -/\n  width : 0 .. 9 := 3', '広さ -/\n  width : 0 .. 9 := 3\n  /-- 重さ -/\n  weight : 0 .. 9 := 1') },
  { name: 'ファイルを足す', change: files => swap('Step', 'grow step1', 'grow more')(swap('Step', 'import Game.World', 'import Game.World\nimport Game.More')({ ...files, More: file(['Game.Base'], 'def more : Nat := 3') })) },
  { name: 'ほかのファイルで使う記法', change: both(swap('Base', 'macro "seven"', 'infixl:65 " +++ " => Nat.add\n\nmacro "seven"'), swap('Use', ':= seven', ':= seven +++ 1')) },
  { name: '記法の前にある型の間違い', change: both(swap('Base', 'spare : Nat := 4', 'spare : Nat := "x"'), swap('Use', 'def useSeven : Nat := seven', 'infixl:65 " +++ " => Nat.add\n\ndef useSeven : Nat := seven +++ 1')), wrong: ['Base', ''] },
  { name: 'simpの付いた間違い', change: swap('Base', '@[simp] theorem', '@[simp] theorem bad : spare = 9 := rfl\n\n@[simp] theorem'), wrong: ['Base', ''] },
  { name: 'インスタンスの間違い', change: swap('Use', 'section', 'instance odd : Inhabited Input := 3\n\nsection'), wrong: ['Use', ''] },
  { name: '型の間違いと、広く効く変更', change: both(swap('Base', 'unused : Nat := 5', 'unused : Nat := "x"'), swap('Base', '`(7)', '`(8)')), wrong: ['Base', ''] },
  { name: '前提の変更と、広く効く変更', before: swap('Base', '@[simp] theorem', 'theorem doubled : twice 1 = 2 := rfl\n\n@[simp] theorem'), change: both(swap('Base', 'n * 2', 'n * 3'), swap('Base', '`(7)', '`(8)')), wrong: ['Base', ''] },
  { name: '広く効く変更を続ける', before: both(swap('Base', 'spare : Nat := 4', 'spare : Nat := 70'), swap('Base', '`(7)', '`(8)')), change: swap('Base', '`(8)', '`(9)') },
  { name: '外へ出す名前', change: both(swap('Base', 'def step1', '@[noinline, export game_added] def added (n : Nat) : Nat := n + 1\n\ndef step1'), swap('Step', 'grow step1', 'grow (added 1)')) },
  { name: '例の前提', before: swap('Use', 'section', 'example : limit < 9 := by decide\n\nsection'), change: swap('Base', 'limit : Nat := 8', 'limit : Nat := 20'), wrong: ['Use', ''] },
  { name: '計算して確かめる前提', before: swap('Use', 'section', '#guard twice 1 == 2\n\nsection'), change: swap('Base', 'n * 2', 'n * 3'), wrong: ['Use', ''] },
  { name: '後から付ける属性', before: swap('Use', 'section', 'theorem four : twice 2 = 4 := by rfl\n\nsection'), change: swap('Base', 'class Scored', 'attribute [irreducible] twice\n\nclass Scored'), wrong: ['Use', ''] },
  { name: '宣言を移す', change: both(swap('Base', 'def step1 : Nat := 1\n\n', ''), swap('Use', 'section', 'def step1 : Nat := 1\n\nsection')) },
  { name: '宣言の移動と、広く効く変更', change: both(swap('Base', 'def step1 : Nat := 1\n\n', ''), swap('Use', 'section', 'def step1 : Nat := 1\n\nsection'), swap('Base', '`(7)', '`(8)')) },
  { name: 'フィールドの初期値', change: swap('Ward1', 'count : Nat := 0', 'count : Nat := 5'), moves: true },
  { name: 'フィールドの初期値を消す', change: swap('Ward1', 'count : Nat := 0', 'count : Nat'), wrong: ['World', ''] },
  { name: '例の、名前に現れない前提', before: swap('Use', 'section', '#guard Scored.score 1 == 1\n\nsection'), change: swap('Base', 'fun n => n⟩', 'fun n => n + 1⟩'), wrong: ['Use', ''] },
  { name: '途中で切れたimport', change: swap('Use', 'import Game.Base', 'import Game.Base\nimport'), wrong: ['Use', ''] },
  { name: 'importの無いファイルの名前を使う', before: files => swap('World', 'import Game.Use', 'import Game.Far\nimport Game.Use')({ ...files, Far: file(['Game.Base'], 'def far : Nat := 3') }), change: beforeTotal('def lone : Nat := far'), wrong: ['Use', '`Game.Far` を読み込んでいません'] },
  { name: 'sorryで黙らせる', change: beforeTotal('def lone : Nat := sorry'), wrong: ['Use', 'sorry'] },
  { name: '例の中のsorry', change: beforeTotal('example : 1 = 2 := by sorry'), wrong: ['Use', 'sorry'] },
  { name: '証明の無い公理', change: beforeTotal('axiom lone : 1 = 2'), wrong: ['Use', '公理'] },
  { name: 'partialへ逃げる', change: beforeTotal('partial def lone (n : Nat) : Nat := lone (n + 1)'), wrong: ['Use', 'partial'] },
  { name: '!の付いた取り出し', change: beforeTotal('def lone (a : Array Nat) : Nat := a[5]!'), wrong: ['Use', '!'] },
  { name: '無い時に止める', change: beforeTotal('def lone : Nat → Nat | 0 => unreachable! | n => n'), wrong: ['Use', 'panic'] },
  { name: '同じファイルで状態を作る', change: beforeTotal('def lone : Lamp.Lit := { oil := 1 }'), wrong: ['Use', '状態 Game.Lamp.Lit'] },
  { name: '同じファイルで状態を書き換える', change: beforeTotal('def lone (l : Lamp.Lit) : Lamp.Lit := { l with oil := 1 }'), wrong: ['Use', '状態 Game.Lamp.Lit'] },
  { name: 'opaqueで状態を作る', change: beforeTotal('opaque lone : Lamp.Lit := { oil := 1 }'), wrong: ['Use', '状態 Game.Lamp.Lit'] },
  { name: 'ほかのmachineの遷移の中で状態を作る', change: beforeTotal('/-- 棚 -/\nmachine Shelf where\n  /-- 有 -/\n  state Full where\n    /-- 灯り -/\n    lamp : Lamp.Lit\n  /-- 置く -/\n  entry fill : Full := { lamp := { oil := 1 } }'), wrong: ['Use', '状態 Game.Lamp.Lit'] },
  { name: '名簿を受け取るmachine', change: beforeTotal(`${chasing(', lost => Rest', ', lost => forget')}\n\ndef moved (m : @& Crowd.Remap old new) (d : Duty old) : Duty new := d.follow m`) },
  { name: '相手が消えた時の行き先を変える', before: beforeTotal(chasing(', lost => Rest', ', lost => forget')), change: swap('Use', 'lost => Rest\n    /-- 当たった相手', 'lost => gone\n    /-- 当たった相手') },
  { name: '相手が消えた時を書かない', change: beforeTotal(chasing('', ', lost => forget')), wrong: ['Use', '`target` の相手が消えた時'] },
  { name: '列の相手が消えた時を書かない', change: beforeTotal(chasing(', lost => Rest', '')), wrong: ['Use', '`struck` の相手が消えた時'] },
  { name: '消えた相手を、次の状態でも指す', change: beforeTotal(chasing(', lost => Again { target }', ', lost => forget')), wrong: ['Use', '`target` の相手は消えた'] },
  { name: '相手が消えた時の行き先が回る', change: beforeTotal(chasing(', lost => Chase { target := struck, struck }', ', lost => forget')), wrong: ['Use', '一回り'] },
  { name: '名簿を受け取る状態を外で作る', change: beforeTotal(`${chasing(', lost => Rest', ', lost => forget')}\n\ndef lone (r : Ref foes) : Duty.Again foes := { target := r }`), wrong: ['Use', '状態 Game.Duty.Again'] },
  { name: '状態を読む', change: beforeTotal('deriving instance Repr, BEq for Lamp.Lit\n\ndef lone (l : Lamp.Lit) : Nat := l.oil') },
  { name: '群れの中の配列を読む', change: beforeTotal('def lone (c : Crowd names Nat) : Array Nat := c.items'), wrong: ['Use', 'Igata.Crowd.items'] },
  { name: '参照の番号を読む', change: beforeTotal('def lone (r : Ref names) : Nat := r.index'), wrong: ['Use', 'Igata.Ref.index'] },
  { name: '分解して、群れの中の配列を読む', change: beforeTotal('def lone (c : Crowd names Nat) : Array Nat := let ⟨items, _⟩ := c; items'), wrong: ['Use', '内側の `Igata.Crowd'] },
  { name: '分解して、参照の番号を読む', change: beforeTotal('def lone : Ref names → Nat | ⟨i, _⟩ => i'), wrong: ['Use', '内側の `Igata.Ref'] },
  { name: '式の中のunsafe', change: beforeTotal('def lone (n : Nat) : Nat := unsafe unsafeCast n'), wrong: ['Use', 'unsafe'] },
  { name: '証明を途中で止める', change: beforeTotal('example : 1 = 2 := by stop rfl'), wrong: ['Use', 'sorry'] },
  { name: '外の関数につなぐ', change: beforeTotal('@[extern "nope"] opaque lone (n : Nat) : Nat'), wrong: ['Use', 'extern'] },
  { name: '確かめない中身に差し替える', change: beforeTotal('def other : Nat := 2\n\n@[implemented_by other] def lone : Nat := 1'), wrong: ['Use', 'implemented_by'] },
  { name: '状態を比べる', change: beforeTotal('deriving instance DecidableEq for Lamp.Lit, Lamp.Dark\n\ndef lone (l : Lamp.Lit) : Nat := match _h : l with | ⟨oil⟩ => oil') },
  { name: '型を継ぐ', change: both(beforeTotal('/-- 札 -/\nstructure Plain where\n  /-- 1 -/\n  one : Nat := 1\nderiving Repr\n\n/-- 厚い札 -/\nstructure Thick extends Plain where\n  /-- 2 -/\n  two : Nat := 2\nderiving Repr'), swap('World', 'where\n', 'where\n  /-- 札 -/\n  thick : Thick := {}\n')) },
  { name: 'モデルから見た目を使う', change: beforeTotal('def lone : Motion := Change.fade 0 1 |>.over 5'), wrong: ['Use', '見た目か音'] },
  { name: 'フィールドの表示名が無い', change: swap('Ward1', '  /-- 命 -/\n', ''), wrong: ['Ward1', 'Game.Ward1.life'] },
  { name: '遷移の表示名が無い', change: swap('Use', '  /-- 点ける -/\n', ''), wrong: ['Use', 'Game.Lamp.Dark.light'] },
  { name: '操作の表示名が無い', change: swap('Actions', '  /-- もどす -/\n', ''), wrong: ['Actions', '表示名'] },
  { name: '無い入力を使う', change: swap('Actions', 'keyZ', 'keyZed'), wrong: ['Actions', '`keyZed` という入力は無い'] },
  { name: '1つの入力を2つの操作に使う', change: swap('Actions', 'keyZ', 'keyW'), wrong: ['Actions', '`keyW` は、もう `walk`'] },
  { name: 'はらいで歩く', change: swap('Actions', 'wasd', 'swipe'), wrong: ['Actions', '`swipe` は `Move` に割り当てられない'] },
  { name: '入力の中身を読む', change: beforeTotal('def raw (i : Input) : UInt32 := i.held'), wrong: ['Use', 'Igata.Input'] },
  { name: '横だけの操作の残りを、ほかに割り当てる', change: both(swap('Actions', 'Move', 'Across'), swap('Actions', 'keyZ', 'arrowUp, keyW')) },
  { name: '横だけの操作が使う入力を、ほかに割り当てる', change: both(swap('Actions', 'Move', 'Across'), swap('Actions', 'keyZ', 'keyA')), wrong: ['Actions', '`keyA` は、もう `walk`'] },
  { name: 'どの状態からでも行ける遷移', change: beforeTotal(`${anyState('transition halt (_d : Door)')}\n\ndef halted (d : Door) : Door := .closed d.halt`) },
  { name: '別の扉も受け取る遷移', change: beforeTotal(`${anyState('transition halt (_other : Door) (_o : Open)')}\n\ndef halted (d : Door) (o : Door.Open) : Door := .closed (o.halt d)`) },
  { name: '名簿を受け取るmachineで、どの状態からでも行ける遷移', change: beforeTotal(`${chasing(', lost => Rest', ', lost => forget')}\n  /-- 休ませる -/\n  transition calm (_d : Duty) (_others : Array (Duty foes)) : Rest := {}\n\ndef calmed (d : Duty foes) : Duty foes := .rest (d.calm #[])`) },
  { name: '隅に置く部品を、ボタンの中に書く', change: swap('Look', '@[export game_hear]', 'def cornered : Ui Nat Unit := Ui.button 1 (Ui.pinned .topRight 12 (Ui.text "a" 9 default))\n\n@[export game_hear]'), wrong: ['Look', 'Pinned'] },
  { name: '行き先ごとに名前を付けた遷移', change: beforeTotal(ajar('', '/-- 開いたまま -/ Open | /-- 閉まる -/ Closed')) },
  { name: '名前の無い行き先がある遷移', change: beforeTotal(ajar('', '/-- 開いたまま -/ Open | Closed')), wrong: ['Use', '`Closed` へ行く時の表示名'] },
  { name: '行き先が2つある遷移に、前から名前を付ける', change: beforeTotal(ajar('/-- 揺れる -/', '/-- 開いたまま -/ Open | /-- 閉まる -/ Closed')), wrong: ['Use', '行き先ごとに書く'] },
  { name: '行き先が1つの遷移で、行き先に名前を付ける', change: beforeTotal(anyState('transition halt (_d : Door)').replace(': Closed :=', ': /-- 閉まる -/ Closed :=')), wrong: ['Use', '`halt` の前に書く'] },
  { name: 'どの状態からでも行ける遷移を、entryと書く', change: beforeTotal(anyState('entry halt (_d : Door)')), wrong: ['Use', 'transition と書く'] },
  { name: '出発する状態のフィールドを、黙って捨てる', change: beforeTotal(torch('Off')), wrong: ['Use', '`oil`, `glow` を、読まずに捨てている'] },
  { name: '取り出したフィールドの残りを、黙って捨てる', change: beforeTotal(torch('Off', 'match l with | ⟨_, _, wick⟩ => { wick }')), wrong: ['Use', '`oil`, `glow` を、読まずに捨てている'] },
  { name: '証明でだけ使ったフィールドを、黙って捨てる', change: beforeTotal(torch('Off', 'have _same : l = l := rfl; { wick := l.wick }')), wrong: ['Use', '`oil`, `glow` を、読まずに捨てている'] },
  { name: '捨てるフィールドの一部だけに印を付ける', change: beforeTotal(torch('Off drops oil')), wrong: ['Use', '`glow` を、読まずに捨てている'] },
  { name: '捨てるフィールドに印を付ける', change: beforeTotal(torch('Off drops oil, glow')) },
  { name: '捨てていないフィールドに印を付ける', change: beforeTotal(torch('Off drops oil, glow, wick')), wrong: ['Use', '`wick` は、黙って捨てていない'] },
  { name: '画面が使ったキーは、同じキーの操作に渡らない', change: swap('Look', '@[export game_hear]', `${received('Ui.onMove id (Ui.text "a" 9 default)', 'heard.act == some .left && heard.rest.walk == .zero && heard.rest.undo')}

${received('Ui.text "a" 9 default', 'heard.act.isNone && heard.rest.walk == Dir.left.vec && heard.rest.undo')}\n\n@[export game_hear]`) },
  { name: '地図の読めない印', change: beforeTotal(drawing(['..#', '#?.'])), wrong: ['Use', '2行目の2文字目'] },
  { name: '長さの違う行のある地図', change: beforeTotal(drawing(['..#', '#..#'])), wrong: ['Use', '2行目が読めない'] },
  { name: '読める地図', change: beforeTotal(drawing(['..#', '#..'])) },
  { name: '曲を付ける', change: humming('c4 - . e4') },
  { name: '楽譜の無い音', change: humming('c4 - . h4'), wrong: ['Look', '1行目の8文字目'] },
  { name: '長さの違う小節', change: humming('c4 - .'), wrong: ['Look', '1小節は4個で書く'] },
  { name: '伸ばす音の無い楽譜', change: humming('c4 . - e4'), wrong: ['Look', '伸ばす音が無い'] },
  { name: '調整値の表示名が無い', change: swap('Tuning', '  /-- 広さ -/\n', ''), wrong: ['Tuning', 'Game.Tuning.width'] },
  { name: 'モデルに加えた型の表示名が無い', before: beforeTotal('structure Plain where\n  one : Nat := 1\nderiving Repr'), change: swap('World', 'where\n', 'where\n  /-- 札 -/\n  plain : Plain := {}\n'), wrong: ['Use', 'Game.Plain'] },
];

function write(dir, files) {
  const at = path.join(dir, 'Game'); fs.mkdirSync(at, { recursive: true });
  for (const f of fs.readdirSync(at)) if (!(path.parse(f).name in files)) fs.rmSync(path.join(at, f));
  for (const [name, text] of Object.entries(files)) { const f = path.join(at, `${name}.lean`); if (!fs.existsSync(f) || fs.readFileSync(f, 'utf8') !== text) fs.writeFileSync(f, text); }
}

const opened = async () => new Session(await Runtime.load(fs.readFileSync(path.join(root, 'runtime/rt.wasm'))));
const play = s => { s.fresh(1); for (let t = 0; t < 12; t++) s.step({ held: 0, x: 0, y: 0 }); return `${s.dump()} ${[...s.draw()]}`; };

async function swapped(home) {
  const dir = path.join(home, 'swapped'), files = fixture(2), results = new Map(); write(dir, files);
  const compiler = new Compiler(dir, { settlesLater: true }); await compiler.start();
  const read = bytes => bytes, take = (s, code, r) => s.load(code, read, r.fingerprint, r.model.knobs.map(k => k.default));
  const live = await opened(); let code = null;
  const refined = async r => { const w = await compiler.refine(); if (w) code = { whole: w.wasm, patches: [] }; const s = await opened(); await take(s, code, r); return play(s); };
  const save = async now => {
    write(dir, now); const r = await compiler.build(); if (!r.ok) throw new Error(found(r));
    code = r.wasm ? { whole: r.wasm, patches: [] } : r.patch ? { ...code, patches: [...code.patches, r.patch] } : code;
    if (live.state) {
      const was = play(live); if (await live.load(code, read, r.fingerprint, r.model.knobs.map(k => k.hi + 1)).then(() => true, () => false)) throw new Error('調整値が範囲の外なのに読み込めた');
      if (play(live) !== was) throw new Error('読み込みに失敗すると、元の動きに戻らない');
    }
    await take(live, code, r); return r;
  };
  try {
    const plain = await refined(await save(files));
    for (const { name, before = x => x, change, wrong, moves } of changes) {
      if (wrong) continue;
      try {
        if (before(files) !== files) await save(before(files));
        const r = await save(change(before(files))), patched = play(live), whole = await refined(r);
        if (patched !== whole) results.set(name, `差し替えると ${patched}\n    作り直すと ${whole}`);
        else if (moves && patched === plain) results.set(name, '変更が結果に出ていない');
        await save(files); if (play(live) !== plain) results.set(name, '差し替えで元に戻らない');
      } catch (e) { results.set(name, `差し替えられない: ${e.stack ?? e}`); }
    }
  } finally { compiler.stop(); }
  return results;
}

const mistake = r => r.notes.find(n => n.severity === 'error');
const found = r => { const n = mistake(r); return n ? `${n.file}:${n.line} ${n.text}` : JSON.stringify(r); };

async function through(wards, home) {
  const dir = path.join(home, `wards${wards}`), files = fixture(wards), results = new Map(); write(dir, swap('Look', 'def heard', 'def unheard')(files));
  const compiler = new Compiler(dir, { settlesLater: true }); await compiler.start();
  const same = async () => { const quick = await compiler.settled(); if (!quick.ok) return `裏の検査だけが間違いを見つけた: ${found(quick)}`; const whole = await compiler.afresh(); return whole.ok && !whole.changed.length ? null : whole.ok ? `全体の検査と、${whole.changed.join('、')} の結果が違う` : `全体の検査だけが間違いを見つけた: ${found(whole)}`; };
  try {
    if ((await compiler.check()).ok) throw new Error('約束の宣言が無いのに通った');
    write(dir, files); const first = await compiler.check(), unlike = first.ok ? await same() : found(first); if (unlike) throw new Error(`起動した時に、${unlike}`);
    for (const { name, before = x => x, change, wrong } of changes) {
      const start = before(files); if (start !== files) { write(dir, start); const r = await compiler.check(), odd = r.ok ? await same() : found(r); if (odd) { results.set(name, { problem: `準備で、${odd}` }); continue; } }
      write(dir, change(start)); const r = await compiler.check(); let problem;
      if (wrong) problem = r.ok ? '間違いを見落とした' : mistake(r).file.endsWith(`${wrong[0]}.lean`) && mistake(r).text.includes(wrong[1]) ? null : `違う間違いを知らせた: ${found(r)}`;
      else problem = r.ok ? await same() : `間違いは無いのに止まった: ${found(r)}`;
      results.set(name, { checked: r.checked, problem });
      write(dir, files); const back = await compiler.check(), left = back.ok ? await same() : found(back);
      if (left && !problem) results.get(name).problem = `元に戻すと、${left}`;
    }
  } finally { compiler.stop(); }
  return results;
}

async function removed(home) {
  const dir = path.join(home, 'removed'), files = fixture(2), compiler = new Compiler(dir, { settlesLater: true }); write(dir, files); await compiler.start();
  const linked = async now => { write(dir, now); const r = await compiler.build(); if (!r.ok) throw new Error(found(r)); };
  const noted = { ...files, Note: file(['Game.Base'], 'theorem note : twice 0 = 0 := rfl') };
  const clashing = { ...files, Note: file(['Game.Base'], '@[export game_same] def one (n : Nat) : Nat := n\n\n@[export game_same] def other (n : UInt32) : UInt32 := n') };
  try {
    for (const now of [files, noted, files, noted, files]) await linked(now);
    if (await linked(clashing).then(() => true, () => false)) return 'Cにできない宣言が通った';
    await linked(files); await compiler.refine(); return null;
  } catch (e) { return String(e.message); } finally { compiler.stop(); }
}

async function started(home) {
  const files = fixture(2), dir = path.join(home, 'started'), begin = async now => { write(dir, now); const compiler = new Compiler(dir, { settlesLater: true }); await compiler.start(); return compiler; };
  const broken = await begin(both(swap('Ward1', 'w.count + n)', '"a")'), swap('Use', 'extra + spare', 'extra + "b"'))(files));
  try {
    const wrong = (await broken.check()).notes.filter(n => n.severity === 'error').map(n => path.basename(n.file)).sort().join(' ');
    if (wrong !== 'Use.lean Ward1.lean') return `間違いのあるファイルが ${wrong} になった`;
    write(dir, files); const r = await broken.check(); if (!r.ok) return `直しても、${found(r)}`;
  } finally { broken.stop(); }
  const unimported = await begin(both(swap('Use', 'def total', 'def far : Ward1 := {}\n\ndef total'), swap('World', 'import Game.Ward1\nimport Game.Ward2\nimport Game.Use', 'import Game.Use\nimport Game.Ward1\nimport Game.Ward2'))(files));
  try { const r = await unimported.check(); if (r.ok) return 'importの無い名前を見落とした'; if (!r.doubtful) return '疑わしい間違いと知らせなかった'; } finally { unimported.stop(); }
  const twin = (k, type) => swap(`Ward${k}`, `structure Ward${k} where`, `structure Twin where\n  only : ${type}\n\nstructure Ward${k} where`);
  const twins = await begin(both(twin(1, 'Nat'), twin(2, 'String'))(files));
  try { if ((await twins.check()).ok) return 'つながりの無いファイルの、同じ名前の宣言を見落とした'; } finally { twins.stop(); }
  const split = await begin(both(staged, apart)(files));
  try { if ((await split.check()).ok) return '組み立てに届かない規則を見落とした'; } finally { split.stop(); }
  const attributed = both(swap('Ward1', 'theorem', 'attribute [irreducible] twice\n\ntheorem'), swap('World', 'end Game', 'theorem four : twice 2 = 4 := by rfl\n\nend Game'));
  const hidden = await begin(attributed(files));
  try { return (await hidden.check()).ok ? 'つながりの無いファイルで付けた属性を見落とした' : null; } finally { hidden.stop(); }
}

async function named(home) {
  const files = fixture(2), dir = path.join(home, 'named'), compiler = new Compiler(dir, { settlesLater: true }), label = '  /-- 足したフィールド -/\n';
  const kinds = {
    '構造体のフィールド': (now, label) => swap('Ward1', '  /-- 命 -/', `${label}  more : Nat := 0\n  /-- 命 -/`)(now),
    '性質のフィールド': (now, label) => both(swap('Use', 'def useSeven', `/-- 濡れる -/\ntrait Wet where\n${label}  drops : Nat\n\n/-- 布 -/\nstructure Cloth has Wet\n\nderiving instance Repr for Cloth\n\ndef useSeven`),
      swap('World', 'where\n', 'where\n  /-- 布 -/\n  cloth : Cloth := { drops := 1 }\n'))(now),
    '2つの親から継ぐフィールド': (now, label) => both(swap('Use', 'def useSeven', `/-- 甲 -/\nstructure A where\n  /-- 1 -/\n  one : Nat := 1\nderiving Repr\n\n/-- 乙 -/\nstructure B extends A\nderiving Repr\n\n/-- 丙 -/\nstructure C extends A where\n${label}  two : Nat := 2\nderiving Repr\n\n/-- 丁 -/\nstructure D extends B, C\nderiving Repr\n\ndef useSeven`),
      swap('World', 'where\n', 'where\n  /-- 丁 -/\n  d : D := {}\n'))(now),
  };
  try {
    write(dir, files); await compiler.start(); const first = await compiler.check(); if (!first.ok) return found(first);
    for (const [kind, add] of Object.entries(kinds)) {
      write(dir, add(files, '')); if ((await compiler.check()).ok) return `${kind}: 表示名が無いのに通った`;
      write(dir, add(files, label)); const r = await compiler.check(); if (!r.ok) return `${kind}: 表示名を足しても、${found(r)}`;
      if (r.fingerprint === first.fingerprint) return `${kind}: 状態の型が変わったのに、同じ型と知らせた`;
      const whole = await compiler.afresh(); if (whole.fingerprint !== r.fingerprint) return `${kind}: 全体の検査と、状態の型の指紋が違う`;
      write(dir, files); await compiler.check();
    }
    return null;
  } finally { compiler.stop(); }
}

export async function reload(log = console.log) {
  await buildEngine(); const home = path.join(root, '.igata/reload', String(process.pid));
  try {
    const [small, large, lost, unlike, late, stuck] = await Promise.all([through(2, home), through(12, home), removed(home), swapped(home), started(home), named(home)]); let bad = [lost, late, stuck].filter(Boolean).length;
    log(`${late ? '✗' : '✓'} 間違い、importの漏れ、同じ名前、離れた所で付けた属性があるまま起動する${late ? `\n    ${late}` : ''}`);
    log(`${stuck ? '✗' : '✓'} 書き忘れた表示名を足す${stuck ? `\n    ${stuck}` : ''}`);
    log(`${lost ? '✗' : '✓'} ファイルを消す、戻す、Cにできないまま消す${lost ? `\n    ${lost}` : ''}`);
    for (const { name, checked } of changes) {
      const a = small.get(name), b = large.get(name), grown = checked !== undefined && (a.checked !== checked || b.checked !== checked);
      const problem = a.problem ?? b.problem ?? unlike.get(name) ?? (grown ? `検査し直した宣言は ${checked} 個のはずが、小さいゲームで ${a.checked} 個、大きいゲームで ${b.checked} 個` : null);
      if (problem) bad++; log(`${problem ? '✗' : '✓'} ${name}${problem ? `\n    ${problem}` : checked === undefined ? '' : `(検査し直した宣言 ${checked} 個)`}`);
    }
    return !bad;
  } finally { fs.rmSync(home, { recursive: true, force: true }); }
}
