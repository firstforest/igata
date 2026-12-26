import fs from 'node:fs';
import path from 'node:path';
import { root, buildEngine, Compiler } from './build.mjs';

const range = n => Array.from({ length: n }, (_, k) => k + 1);
const file = (imports, body) => `${imports.map(i => `import ${i}`).join('\n')}\nnamespace Game\nopen Igata\n\n${body}\nend Game\n`;

const ward = k => file(['Game.Base'], `structure Ward${k} where
  count : Nat := 0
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
  Base: file(['Game.Tuning'], `def limit : Nat := 8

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
  Use: file(['Game.Base'], `def useSeven : Nat := seven

section
variable (extra : Nat)

def useExtra : Nat := extra + spare
end
`),
  World: file([...range(wards).map(k => `Game.Ward${k}`), 'Game.Use'], `inductive Cue | tick

structure World where
${range(wards).map(k => `  ward${k} : Ward${k} := {}`).join('\n')}
deriving Repr
`),
  Step: file(['Game.World'], `@[export game_init] def init (_ : UInt32) : World := {}

@[export game_step] def step [Tuning] (w : World) (_ : Input) : World × Array Cue := ({ w with ward1 := w.ward1.grow step1 }, #[.tick])
`),
  Look: file(['Game.World'], `@[export game_draw] def look [Tuning] (w : World) : FloatArray := #[w.ward1.score.toFloat, Tuning.speed.val].foldl .push .empty

@[export game_hear] def heard (cues : Array Cue) : FloatArray := cues.foldl (fun a _ => a.push 1) .empty

@[export game_dump] def dump (w : World) : String := toString (repr w)
`),
});

const swap = (name, from, to) => files => { if (!files[name].includes(from)) throw new Error(`${name} に「${from}」が無い`); return { ...files, [name]: files[name].replace(from, () => to) }; };
const both = (...fs) => files => fs.reduce((x, f) => f(x), files);
const each = f => files => Object.keys(files).filter(n => /^Ward/.test(n)).reduce((x, n) => f(n)(x), files);

const changes = [
  { name: '関数の中身', change: swap('Ward1', 'w.count + n)', 'w.count + n + 1)'), checked: 1 },
  { name: '共有する関数の中身', change: swap('Base', 'n * 2', 'n + n'), checked: 1 },
  { name: '共有する値', change: swap('Base', 'step1 : Nat := 1', 'step1 : Nat := 2') },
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
  { name: 'つまみ', change: swap('Tuning', '広さ -/\n  width : 0 .. 9 := 3', '広さ -/\n  width : 0 .. 9 := 3\n  /-- 重さ -/\n  weight : 0 .. 9 := 1') },
  { name: 'ファイルを足す', change: files => swap('Step', 'grow step1', 'grow more')(swap('Step', 'import Game.World', 'import Game.World\nimport Game.More')({ ...files, More: file(['Game.Base'], 'def more : Nat := 3') })) },
];

function write(dir, files) {
  const at = path.join(dir, 'Game'); fs.mkdirSync(at, { recursive: true });
  for (const f of fs.readdirSync(at)) if (!(path.parse(f).name in files)) fs.rmSync(path.join(at, f));
  for (const [name, text] of Object.entries(files)) { const f = path.join(at, `${name}.lean`); if (!fs.existsSync(f) || fs.readFileSync(f, 'utf8') !== text) fs.writeFileSync(f, text); }
}

const mistake = r => r.notes.find(n => n.severity === 'error');
const found = r => { const n = mistake(r); return n ? `${n.file}:${n.line} ${n.text}` : JSON.stringify(r); };

async function through(wards, home) {
  const dir = path.join(home, `wards${wards}`), files = fixture(wards), results = new Map(); write(dir, files);
  const compiler = new Compiler(dir); await compiler.start();
  const same = async () => { const whole = await compiler.whole(); return whole.ok && !whole.changed.length ? null : whole.ok ? `全体の検査と、${whole.changed.join('、')} の結果が違う` : `全体の検査だけが間違いを見つけた: ${found(whole)}`; };
  try {
    const first = await compiler.check(); if (!first.ok) throw new Error(found(first));
    for (const { name, change, wrong } of changes) {
      write(dir, change(files)); const r = await compiler.check(); let problem;
      if (wrong) problem = r.ok ? '間違いを見落とした' : mistake(r).file.endsWith(`${wrong[0]}.lean`) && mistake(r).text.includes(wrong[1]) ? null : `違う間違いを知らせた: ${found(r)}`;
      else problem = r.ok ? await same() : `間違いは無いのに止まった: ${found(r)}`;
      results.set(name, { checked: r.checked, problem });
      write(dir, files); const back = await compiler.check(), left = back.ok ? await same() : found(back);
      if (left && !problem) results.get(name).problem = `元に戻すと、${left}`;
    }
  } finally { compiler.stop(); }
  return results;
}

export async function reload(log = console.log) {
  await buildEngine(); const home = path.join(root, '.igata/reload', String(process.pid));
  try {
    const [small, large] = await Promise.all([through(2, home), through(12, home)]); let bad = 0;
    for (const { name, checked } of changes) {
      const a = small.get(name), b = large.get(name), grown = checked !== undefined && (a.checked !== checked || b.checked !== checked);
      const problem = a.problem ?? b.problem ?? (grown ? `検査し直した宣言は ${checked} 個のはずが、小さいゲームで ${a.checked} 個、大きいゲームで ${b.checked} 個` : null);
      if (problem) bad++; log(`${problem ? '✗' : '✓'} ${name}${problem ? `\n    ${problem}` : checked === undefined ? '' : `(検査し直した宣言 ${checked} 個)`}`);
    }
    return !bad;
  } finally { fs.rmSync(home, { recursive: true, force: true }); }
}
