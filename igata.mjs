#!/usr/bin/env -S deno run -A
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { root, buildEngine } from './tools/build.mjs';
import { Project, dev, serve } from './tools/dev.mjs';
import { chooseGame, gameHolding, games, inGame, inRoot, crossings } from './tools/games.mjs';
import { drive, verbs } from './tools/page.mjs';
import { forkPoint, modelAt, nameOfCommit, gamesAt, testChanges } from './tools/before.mjs';
import { changesMarkdown } from './tools/model.mjs';
import { compare } from './host/compare.js';
import { rewrittenMarkdown } from './tools/scenarios.mjs';
import { emptyModel, sheetOf } from './host/shape.js';
import { reload } from './tools/reload.mjs';
import { test } from './tools/test.mjs';
import { Runtime, Session, tuningValues } from './host/core.js';

const help = `使い方: mise igata <コマンド>

  dev                       開発用サーバーを起動する。表示されたアドレスをブラウザで開く。ゲームのコードを保存すると、すぐに反映される
  check                     型と、エンジンとゲームの依存関係を検査し、図(model.md)を生成し直す
  diff [--since main]       モデルの図とテストシナリオの、変更前との差分をMarkdownで出力する
  test [記録] [--plays 回数] [--tick N]  テストシナリオと、常に成り立つべき条件を確認する(記録を渡すと、その記録だけ)
  run  [記録] [--tick N]     画面を使わずに進め、状態をテキストで出力する
  shot [記録] [--tick N] [--out 絵.png]  指定した時点の画面を画像にする
  video [記録] [--tick N] [--seconds 秒] [--out 動画.mp4]  指定した時点までを、音声付きの動画にする(--seconds で、直前の何秒間かに絞る)
  page [操作] [--out 場所] [--size 1280x960]  実際の画面を操作し、撮影する(操作の書き方は下)
  same [記録] [--tick N]     2回再生して、結果が完全に一致するか確認する
  bench [記録] [--set 名前=値,…]  調整値を変えて、1ステップの計算時間を測る
  reload                    ホットリロードで、変更した箇所だけが検査し直され、全体の検査と同じ結果になるか確認する
  dist                      公開用のファイルを dist/ に作る(--about で、公開先の検索用の説明を入れる)

  --game 名前      games/ の中のゲーム。1つしかないときと、games/名前/ の中の記録を渡すときは省略できる。check、diff、test で省略すると、すべてのゲームが対象になる

記録は、画面の「記録を保存」でゲームの replays/ に保存される。省略すると、何も操作しないプレイになる。
  --hold 名前,…    記録の代わりに、押し続ける操作を actions の名前で指定する(例: walk.left)
  --seed N         乱数のシード

page の操作は「;」で並べる。例: mise igata page "tap enter; hold right 60; film 3 10"
${verbs}`;

const args = process.argv.slice(2), command = args.shift(), opt = {}, rest = [];
while (args.length) { const a = args.shift(); if (a.startsWith('--')) opt[a.slice(2)] = args.shift(); else rest.push(a); }
const fail = e => { console.error(e.message ?? e); process.exitCode = 1; };

const typeErrors = p => '型エラー\n' + p.state.notes.map(n => `${n.file}:${n.line}:${n.column} ${n.text}`).join('\n');
const chosen = () => chooseGame(opt.game ?? gameHolding(rest[0]));
const asked = () => opt.game || rest[0] ? [chosen()] : games();
async function project({ extra, level = 'good', game = chosen() } = {}) {
  const p = new Project(game, { extra }), r = await p.start(() => { }, level);
  const problem = r.ok ? p.tuningProblem : typeErrors(p); if (problem) { p.compiler.stop(); throw new Error(problem); }
  return p;
}
function record(actions) {
  if (rest[0]) return JSON.parse(fs.readFileSync(rest[0], 'utf8'));
  const n = +(opt.tick ?? 600), holding = (opt.hold ?? '').split(',').filter(Boolean), bitOf = name => actions.find(c => c.name === name)?.bit;
  const unknown = holding.filter(name => !bitOf(name)); if (unknown.length) throw new Error(`操作 ${unknown.join('、')} はありません。--hold で指定できる操作: ${actions.map(c => c.name).join('、')}`);
  const held = holding.reduce((h, name) => h | bitOf(name), 0), by = signal => actions.filter(c => c.signals.includes(signal)).reduce((h, c) => h | c.bit, 0), confirm = by('Enter'), chooseFirst = by('Digit1'), runs = [[10, 0, 480, 270], [2, confirm, 480, 270]]; for (let t = 12; t < n; t += 30) runs.push([28, held, 480, 270], [2, held | chooseFirst, 480, 270]);
  return { seed: +(opt.seed ?? 1), ticks: n, actions: actions.map(c => c.name), runs };
}
async function session(p, tuning = {}) {
  const rt = await Runtime.load(fs.readFileSync(path.join(root, 'runtime/rt.wasm'))), s = new Session(rt);
  await s.load(p.state.code, p.read, p.state.fingerprint, tuningValues(p.model.knobs, { ...p.tuning, ...tuning })); return s;
}
async function headless(use, tuning) { const p = await project(); try { await use(await session(p, tuning), p); } finally { p.compiler.stop(); } }

function browser() {
  const w = [process.env['PROGRAMFILES(X86)'], process.env.PROGRAMFILES, process.env.LOCALAPPDATA].filter(Boolean);
  const list = [process.env.IGATA_BROWSER, ...w.flatMap(d => [`${d}/Microsoft/Edge/Application/msedge.exe`, `${d}/Google/Chrome/Application/chrome.exe`]),
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser'];
  const b = list.find(f => f && fs.existsSync(f)); if (!b) throw new Error('EdgeかChromeが見つかりません。環境変数 IGATA_BROWSER にパスを設定してください。'); return b;
}

async function capture(out, plan) {
  const p = await project(), exe = browser(), dir = fs.mkdtempSync(path.join(os.tmpdir(), 'igata-')); let child, web;
  try {
    const replay = record((await session(p)).actions), { input, limit } = plan(replay);
    const made = await new Promise((ok, no) => {
      const timer = setTimeout(() => no(new Error(`${path.basename(out)} を作れませんでした(${limit}秒で打ち切り)`)), limit * 1000);
      serve(p, { port: 0, shot: { input: { replay, ...input }, done: d => { clearTimeout(timer); ok(d); }, fail(e) { clearTimeout(timer); no(e); } } }).then(w => {
        web = w; child = spawn(exe, ['--headless=new', '--no-first-run', '--enable-unsafe-swiftshader', ...(process.getuid?.() === 0 ? ['--no-sandbox'] : []), `--user-data-dir=${dir}`, `http://localhost:${w.port}/?shot=1`], { stdio: 'ignore' }); child.on('error', no); child.on('exit', () => no(new Error('ブラウザが途中で終わりました')));
      }, no);
    });
    fs.writeFileSync(out, made); console.log(out);
  } finally { child?.kill(); web?.close(); p.compiler.stop(); setTimeout(() => { try { fs.rmSync(dir, { recursive: true, force: true, maxRetries: 5 }); } catch { } process.exit(); }, 500); }
}

const commands = {
  async dev() { const d = await dev({ game: chooseGame(opt.game), port: +(opt.port ?? 5180) }); process.on('SIGINT', () => { d.stop(); process.exit(); }); },
  async check() { const bad = crossings(); if (bad.length) throw new Error(bad.join('\n')); for (const game of asked()) { const p = await project({ level: 'none', game }); p.compiler.stop(); console.log(`型の検査を通りました。図は ${inRoot(inGame(game, 'model.md'))} にあります。`); } },
  async diff() {
    const commit = forkPoint(opt.since ?? 'main'), parts = [`モデルの図の変更(${nameOfCommit(commit)} から)`];
    const wanted = opt.game ? [opt.game] : [...new Set([...games(), ...gamesAt(commit)])];
    if (!wanted.every(g => games().includes(g) || gamesAt(commit).includes(g))) chooseGame(opt.game);
    await buildEngine();
    for (const game of wanted) {
      const now = !games().includes(game) ? emptyModel : project({ level: 'none', game }).then(p => { p.compiler.stop(); return p.model; }), read = await Promise.allSettled([modelAt(game, commit), now]);
      const failed = read.find(r => r.status === 'rejected'); if (failed) process.exitCode = 1;
      parts.push(`### ${game}`, failed ? String(failed.reason.message ?? failed.reason) : changesMarkdown(compare(...read.map(r => sheetOf(r.value)))), rewrittenMarkdown(testChanges(game, commit)));
    }
    console.log(parts.join('\n\n'));
  },
  run: () => headless(s => { const r = record(s.actions); s.open(r); s.seek(+(opt.tick ?? r.ticks)); console.log(s.dump().slice(0, +(opt.chars ?? 1e9))); console.error(`ステップ ${s.tick}  ハッシュ値 ${s.hash()}`); }),
  async test() {
    const count = (name, usual) => { const v = opt[name] ?? usual; if (!/^\d+$/.test(v) || +v < 1) throw new Error(`--${name} は、1以上の整数で書きます`); return +v; };
    const seed = +(opt.seed ?? 1), plays = count('plays', 40), ticks = count('tick', 3000); if (!Number.isInteger(seed)) throw new Error('--seed は、整数で書きます');
    for (const game of asked()) {
      if (!fs.existsSync(inGame(game, 'Test'))) throw new Error(`games/${game}/ に Test/ がありません`);
      console.log(game); const p = await project({ extra: ['Test'], game });
      try { if (!await test(p, { replay: rest[0] && record([]), seed, plays, ticks })) process.exitCode = 1; } finally { p.compiler.stop(); }
    }
  },
  async reload() { if (!await reload()) process.exitCode = 1; },
  same: () => headless(s => {
    const r = record(s.actions), n = +(opt.tick ?? r.ticks); s.open(r); s.seek(n); const a = s.hash(); s.seek(Math.max(0, n - 200)); s.seek(n); const b = s.hash(); s.restart(); s.seek(n); const c = s.hash();
    console.log(a === b && b === c ? `一致しました(${n}ステップ、ハッシュ値 ${a})` : `一致しません: 通し ${a} / 巻き戻し ${b} / 最初から ${c}`); if (a !== b || b !== c) process.exitCode = 1;
  }),
  async bench() {
    const tuning = Object.fromEntries((opt.set ?? '').split(',').filter(Boolean).map(s => { const [name, value] = s.split('='); return [name, +value]; }));
    await headless(s => {
      const r = record(s.actions); s.open(opt.set ? { ...r, tuning: null } : r); const warm = Math.min(s.log.length - 1, 300); s.seek(warm); const t = [];
      while (!s.live) { const a = performance.now(); s.step(); t.push(performance.now() - a); } t.sort((a, b) => a - b);
      const d = performance.now(); for (let i = 0; i < 50; i++) s.draw();
      console.log(`計算 中央 ${t[t.length >> 1].toFixed(2)} / 99% ${t[Math.floor(t.length * .99)].toFixed(2)} / 最大 ${t.at(-1).toFixed(2)} ミリ秒、描画データの作成 ${((performance.now() - d) / 50).toFixed(2)} ミリ秒(${s.draw().length / 10}個)`);
    }, tuning);
  },
  shot: () => capture(path.resolve(opt.out ?? 'shot.png'), replay => ({ input: { tick: +(opt.tick ?? replay.ticks) }, limit: 60 })),
  video: () => capture(path.resolve(opt.out ?? 'video.mp4'), replay => {
    const to = Math.min(+(opt.tick ?? replay.ticks), replay.ticks), from = Math.max(0, to - Math.round(+(opt.seconds ?? Infinity) * 60)); if (!(from < to)) throw new Error('動画の長さが0秒です。--tick と --seconds を見直します');
    return { input: { film: { from, to } }, limit: 60 + to };
  }),
  async page() {
    const size = (opt.size ?? '1280x960').match(/^(\d+)x(\d+)$/)?.slice(1).map(Number); if (!size) throw new Error('--size は 1280x960 のように書きます');
    const exe = browser(), p = new Project(chooseGame(opt.game)), shotsOfLastRun = path.join(root, '.igata/page'); let web, checked;
    if (!opt.out) fs.rmSync(shotsOfLastRun, { recursive: true, force: true });
    try {
      checked = await p.start(() => { }); web = await serve(p, { port: 0 });
      if (!await drive({ exe, url: `http://localhost:${web.port}/`, script: rest.join(' ') || 'shot', out: path.resolve(opt.out ?? shotsOfLastRun), size })) process.exitCode = 1;
    } catch (e) { if (checked && !checked.ok) e.message += '\n' + typeErrors(p); throw e; } finally { web?.close(); p.compiler?.stop(); }
  },
  async dist() {
    const p = await project(); p.compiler.stop(); const dir = path.join(root, 'dist'); fs.mkdirSync(dir, { recursive: true });
    for (const f of ['core.js', 'gl.js', 'audio.js', 'main.js', 'palette.js', 'film.js', 'mp4.js', 'style.css', 'model.css', 'model.js', 'shape.js', 'compare.js', 'dagre.min.js', 'dagre.LICENSE.txt']) fs.copyFileSync(path.join(root, 'host', f), path.join(dir, f));
    fs.copyFileSync(path.join(root, 'runtime/rt.wasm'), path.join(dir, 'runtime.wasm')); fs.writeFileSync(path.join(dir, 'game.wasm'), p.read(p.state.code.whole));
    const first = { game: p.game, code: { whole: 'game.wasm', patches: [] }, runtime: 'runtime.wasm', knobs: p.model.knobs, palette: p.model.palette, tuning: p.tuning, fingerprint: p.state.fingerprint };
    const page = (name, key, value, more = '') => fs.writeFileSync(path.join(dir, name), fs.readFileSync(path.join(root, 'host', name), 'utf8')
      .replace('</title>', () => '</title>' + more).replace('<script', () => `<script>window.${key} = ${JSON.stringify(value).replaceAll('<', '\\u003c')}</script>\n<script`));
    page('index.html', 'IGATA', first, opt.about ? `\n<meta name="claude:search" content="${opt.about.replaceAll('"', '&quot;')}">` : ''); page('model.html', 'IGATA_MODEL', p.model);
    console.log(`${dir} に作りました。HTTPで配信できる場所ならどこにでも置けます。`);
  },
};
if (!commands[command]) { console.log(help); if (command) process.exitCode = 1; } else await commands[command]().catch(fail);
